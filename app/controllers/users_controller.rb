class UsersController < ApplicationController
  before_action :login_required, except: [ :new, :create ]
  before_action :require_owner!, only: [ :export_store_data, :close_account ]
  rate_limit to: 10, within: 3.minutes, only: :create,
             unless: -> { MercadoPagoConfig.mock_mode? },
             with: -> { redirect_to signup_url, alert: "Demasiados intentos de registro. Intentá nuevamente en unos minutos." }

  def new
    @user = User.new
  end

  def create
    @user = User.new(user_params)
    if @user.save
      session[:user_id] = @user.id
      redirect_to root_url, notice: "¡Cuenta creada! Ya iniciaste sesión."
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
    @user = current_user
  end

  def update
    @user = current_user
    if @user.update(user_params)
      if @user.owner? && @user.store.present? && params[:store].present?
        @user.store.update(store_transfer_params)
      end
      redirect_to root_url, notice: "Tu perfil fue actualizado."
    else
      render :edit, status: :unprocessable_content
    end
  end

  def export_store_data
    payload = Privacy::ExportStoreData.call(current_store, requested_by: "owner:#{current_user.id}")
    send_data JSON.pretty_generate(payload),
              filename: "fidecard-comercio-#{current_store.id}-datos.json",
              type: "application/json; charset=utf-8",
              disposition: "attachment"
  end

  def close_account
    unless current_user.owner?
      return redirect_to edit_current_user_path, alert: "Solo el titular del comercio puede cerrar la cuenta."
    end

    result = Privacy::CloseStoreAccount.call(current_store, requested_by: "owner:#{current_user.id}")
    if result.ok
      reset_session
      redirect_to login_path, notice: "Cuenta cerrada y datos personales anonimizados (Ley 25.326). Los comprobantes ARCA se conservan 10 años por ley."
    else
      redirect_to edit_current_user_path, alert: result.error
    end
  end

  private

  def user_params
    permitted = [ :nombre, :username, :email, :password, :password_confirmation ]
    permitted << :comercio if current_user.nil? || current_user.owner?
    params.fetch(:user, {}).permit(permitted)
  end

  def store_transfer_params
    params.fetch(:store, {}).permit(:transfer_alias, :transfer_cvu, :transfer_holder_name)
  end
end
