class UsersController < ApplicationController
  before_action :login_required, except: [ :new, :create ]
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

  private

  def user_params
    params.fetch(:user, {}).permit(
      :comercio, :nombre, :username, :email, :password, :password_confirmation
    )
  end

  def store_transfer_params
    params.fetch(:store, {}).permit(:transfer_alias, :transfer_cvu, :transfer_holder_name)
  end
end
