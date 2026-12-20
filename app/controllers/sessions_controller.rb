class SessionsController < ApplicationController
  def new
  end

  def create
    user = User.authenticate(params[:login], params[:password])
    if user
      return_to = session[:return_to]
      reset_session
      session[:return_to] = return_to if return_to.present?
      session[:user_id] = user.id
      redirect_to_target_or_default root_url, notice: "Sesión iniciada correctamente."
    else
      flash.now[:alert] = "Usuario o contraseña incorrectos."
      render :new, status: :unprocessable_content
    end
  end

  def destroy
    reset_session
    redirect_to root_url, notice: "Sesión cerrada."
  end
end
