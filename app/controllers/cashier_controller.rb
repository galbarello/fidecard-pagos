class CashierController < ApplicationController
  before_action :login_required

  def show
    @products = current_store.products.active.with_attached_photo.order(:name)
  end
end
