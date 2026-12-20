module ControllerAuthentication
  def self.included(controller)
    controller.send :helper_method, :current_user, :current_store, :logged_in?, :redirect_to_target_or_default
  end

  def current_user
    @current_user ||= User.includes(:store).find_by(id: session[:user_id]) if session[:user_id]
  end

  def current_store
    current_user&.store
  end

  def logged_in?
    current_user.present?
  end

  def login_required
    unless logged_in?
      store_target_location
      redirect_to login_url, alert: "Por favor ingrese sus credenciales."
    end
  end

  def redirect_to_target_or_default(default, *args)
    target = session.delete(:return_to)
    safe_target = safe_return_path(target)
    redirect_to(safe_target || default, *args)
  end

  private

  def store_target_location
    session[:return_to] = request.fullpath if request.get? || request.head?
  end

  def safe_return_path(path)
    return nil unless path.is_a?(String)
    return nil unless path.start_with?("/") && !path.start_with?("//")

    path
  end
end
