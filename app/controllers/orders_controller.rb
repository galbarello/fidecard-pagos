class OrdersController < ApplicationController
  before_action :login_required

  def new
    provider = params[:provider].presence
    provider = MercadoPagoConfig.default_payment_provider unless provider.in?(Order::PAYMENT_PROVIDERS)
    @order = current_store.orders.new(payment_provider: provider)
  end

  def create
    if params[:commit] == "Validar"
      @order = current_store.orders.new(order_params.merge(payment_provider: "paypal"))
      @card = current_store.cards.find_by(card_number: @order.card_number)
      if @card
        @order.first_name = @card.first_name
        @order.last_name = @card.last_name
        @order.card_expires_on = @card.card_expires_on
      else
        @order.first_name = nil
        @order.last_name = nil
        @order.card_expires_on = nil
      end
      return render :new
    end

    @order = current_store.orders.new(sanitized_order_params)
    @order.user = current_user
    @order.ip_address = request.remote_ip

    respond_to do |format|
      if @order.save
        @order.purchase
        format.html { render_order_outcome(@order) }
        format.json do
          render json: {
            id: @order.id,
            status: @order.status,
            redirect_url: order_path(@order)
          }, status: :created
        end
      else
        format.html { render :new, status: :unprocessable_content }
        format.json { render json: { errors: @order.errors.full_messages }, status: :unprocessable_content }
      end
    end
  end

  def show
    @order = current_store.orders.find(params[:id])
    render_order_outcome(@order, allow_redirect: false)
  end

  def status
    @order = current_store.orders.find(params[:id])
    @order.refresh_status!
    render json: {
      id: @order.id,
      status: @order.status,
      terminal: @order.terminal?,
      redirect_url: order_path(@order)
    }
  end

  def cancel
    @order = current_store.orders.find(params[:id])
    if @order.cancel_qr!
      redirect_to root_path, notice: "Orden QR cancelada."
    else
      redirect_to order_path(@order), alert: "No se pudo cancelar la orden QR."
    end
  end

  def simulate
    unless MercadoPagoConfig.mock_mode?
      return head :forbidden
    end

    @order = current_store.orders.find(params[:id])
    result = Payments::MercadoPagoMockGateway.new.simulate(@order, outcome: params[:outcome])
    @order.apply_payment_result!(result, action: "mock_simulate")

    respond_to do |format|
      format.html { redirect_to order_path(@order) }
      format.json { render json: { id: @order.id, status: @order.status, redirect_url: order_path(@order) } }
    end
  end

  private

  def render_order_outcome(order, allow_redirect: true)
    if allow_redirect && (order.mercado_pago? || order.cash?)
      return redirect_to order_path(order)
    end

    if order.qr_active?
      render :qr
    elsif order.approved?
      render :success
    elsif order.pending_payment?
      render :pending
    else
      render :failure
    end
  end

  def order_params
    params.fetch(:order, {}).permit(
      :payment_provider, :card_number, :first_name, :last_name, :amount,
      :card_type, :finana, :card_verification, :card_expires_on, :description,
      :card_token, :payer_email, :payment_method_id, :issuer_id,
      :payer_identification_type, :payer_identification_number, :cash_received,
      order_items_attributes: [ :product_id, :product_name, :ean, :quantity, :unit_price ]
    )
  end

  def sanitized_order_params
    permitted = order_params
    if permitted[:order_items_attributes].present?
      items = permitted[:order_items_attributes].to_h
      requested_ids = items.values.filter_map { |attrs| attrs["product_id"].presence&.to_i }.uniq
      store_product_ids = requested_ids.any? ? current_store.products.where(id: requested_ids).pluck(:id).to_set : Set.new
      items.each_value do |attrs|
        pid = attrs["product_id"].presence&.to_i
        attrs["product_id"] = nil if pid && !store_product_ids.include?(pid)
      end
      permitted[:order_items_attributes] = items
    end
    permitted
  end
end
