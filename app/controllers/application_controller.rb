class ApplicationController < ActionController::Base
  include ControllerAuthentication
  include Paginatable
  protect_from_forgery with: :exception

  before_action :set_current_context
  helper_method :demo_session?, :current_entitlements

  private

  def current_entitlements
    @current_entitlements ||= current_store&.entitlements
  end

  def require_entitlement!(feature_key, redirect_path: billing_path, message: nil)
    return true if current_entitlements&.allows?(feature_key)

    redirect_to redirect_path, alert: message || "Esta función requiere Plan Comercio o superior."
    false
  end

  def require_owner!
    return true if current_user&.owner?

    redirect_to root_path, alert: "Solo el titular del comercio puede acceder a esta sección."
    false
  end

  def demo_session?
    logged_in? && Demo::StoreSeeder.enabled? && Demo::StoreSeeder.demo_store?(current_store)
  end

  def set_current_context
    Current.user = current_user
  end

  def append_info_to_payload(payload)
    super
    payload[:request_id] = request.request_id
    payload[:remote_ip] = request.remote_ip
    payload[:user_id] = current_user&.id
    payload[:store_id] = current_store&.id
  end
end
