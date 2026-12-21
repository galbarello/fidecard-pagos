class ApplicationController < ActionController::Base
  include ControllerAuthentication
  include Paginatable
  protect_from_forgery with: :exception

  before_action :set_current_context
  helper_method :demo_session?

  private

  def demo_session?
    logged_in? && Demo::StoreSeeder.enabled? && Demo::StoreSeeder.demo_store?(current_store)
  end

  def set_current_context
    Current.user = current_user
  end
end
