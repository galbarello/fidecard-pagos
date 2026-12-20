class ApplicationController < ActionController::Base
  include ControllerAuthentication
  include Paginatable
  protect_from_forgery with: :exception

  before_action :set_current_context

  private

  def set_current_context
    Current.user = current_user
  end
end
