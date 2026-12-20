module Public
  class InvoicesController < ApplicationController
    layout "public_checkout"

    def show
      @invoice = Invoice.includes(:store, :customer, order: :order_items)
                        .authorized
                        .find_by!(public_token: params[:token])
      @store = @invoice.store
    end
  end
end
