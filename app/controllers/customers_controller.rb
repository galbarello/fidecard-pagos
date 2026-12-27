class CustomersController < ApplicationController
  before_action :login_required
  before_action :set_customer, only: [ :show, :edit, :update, :destroy, :adjust_points, :export_data, :forget ]

  def index
    @query = params[:q].to_s.strip
    scope = current_store.customers.search(@query).order(points_balance: :desc, name: :asc)
    @customers, @pagination = paginate(scope)

    respond_to do |format|
      format.html
      format.json { render json: @customers.map { |c| customer_json(c) } }
    end
  end

  def show
    @transactions = @customer.loyalty_transactions.includes(:user, :order).recent.limit(30)

    respond_to do |format|
      format.html
      format.json { render json: customer_json(@customer) }
    end
  end

  def new
    @customer = current_store.customers.new
  end

  def edit
  end

  def create
    @customer = current_store.customers.new(customer_params)

    respond_to do |format|
      if @customer.save
        format.html { redirect_to @customer, notice: "Cliente registrado correctamente." }
        format.json { render json: customer_json(@customer), status: :created, location: @customer }
      else
        format.html { render :new, status: :unprocessable_content }
        format.json { render json: { errors: @customer.errors.full_messages }, status: :unprocessable_content }
      end
    end
  end

  def update
    respond_to do |format|
      if @customer.update(customer_params)
        format.html { redirect_to @customer, notice: "Cliente actualizado correctamente." }
        format.json { render json: customer_json(@customer), status: :ok }
      else
        format.html { render :edit, status: :unprocessable_content }
        format.json { render json: { errors: @customer.errors.full_messages }, status: :unprocessable_content }
      end
    end
  end

  def destroy
    @customer.destroy

    respond_to do |format|
      format.html { redirect_to customers_path, notice: "Cliente eliminado." }
      format.json { head :ok }
    end
  end

  # GET /customers/lookup?q=...
  def lookup
    q = params[:q].to_s.strip
    return render json: { customers: [] } if q.blank?

    exact = current_store.customers.active.find_by(loyalty_code: q.upcase) ||
            current_store.customers.active.find_by(phone: q)
    matches = exact ? [ exact ] : current_store.customers.active.search(q).order(:name).limit(10).to_a

    render json: { customers: matches.map { |c| customer_json(c) } }
  end

  # POST /customers/:id/adjust_points
  def adjust_points
    delta = params[:points_delta].to_i
    if delta == 0
      return redirect_to @customer, alert: "La cantidad de puntos debe ser distinta de cero."
    end

    LoyaltyTransaction.record!(
      customer: @customer,
      delta: delta,
      transaction_type: "adjust",
      user: current_user,
      note: params[:note].presence || "Ajuste manual de puntos"
    )

    redirect_to @customer, notice: "Puntos actualizados (#{delta > 0 ? "+#{delta}" : delta} → #{@customer.reload.points_balance} pts)."
  rescue ActiveRecord::RecordInvalid, ArgumentError => e
    redirect_to @customer, alert: "No se pudo ajustar los puntos: #{e.message}"
  end

  # GET /customers/:id/export_data
  def export_data
    payload = Privacy::ExportCustomerData.call(@customer, requested_by: "merchant:#{current_user.id}")
    send_data JSON.pretty_generate(payload),
              filename: "fidecard-datos-cliente-#{@customer.id}.json",
              type: "application/json; charset=utf-8",
              disposition: "attachment"
  end

  # POST /customers/:id/forget
  def forget
    result = Privacy::ForgetCustomer.call(@customer, requested_by: "merchant:#{current_user.id}")
    msg = if result.retained_invoices_count > 0
      "Cliente anonimizado (Ley 25.326). Se conservan #{result.retained_invoices_count} factura(s) ARCA por obligación legal de 10 años."
    else
      "Cliente anonimizado correctamente conforme a la Ley 25.326."
    end
    redirect_to customers_path, notice: msg
  end

  private

  def set_customer
    @customer = current_store.customers.find(params[:id])
  end

  def customer_params
    params.fetch(:customer, {}).permit(
      :name, :phone, :document_number, :email,
      :instagram_handle, :facebook_handle, :tiktok_handle,
      :notes, :active
    )
  end

  def customer_json(customer)
    {
      id: customer.id,
      name: customer.name,
      phone: customer.phone,
      document_number: customer.document_number,
      email: customer.email,
      instagram_handle: customer.instagram_handle,
      facebook_handle: customer.facebook_handle,
      tiktok_handle: customer.tiktok_handle,
      loyalty_code: customer.loyalty_code,
      points_balance: customer.points_balance,
      lifetime_points: customer.lifetime_points,
      visits_count: customer.visits_count,
      url: customer_path(customer)
    }
  end
end
