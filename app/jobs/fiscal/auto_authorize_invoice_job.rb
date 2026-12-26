# frozen_string_literal: true

module Fiscal
  # Automatically emits an ARCA Factura C when an Order is approved on stores
  # that opted into auto_invoice_on_approval.
  class AutoAuthorizeInvoiceJob < ApplicationJob
    queue_as :default
    retry_on StandardError, wait: :polynomially_longer, attempts: 3

    def perform(order_id)
      order = Order.includes(:store, :customer, :order_items).find_by(id: order_id)
      return unless order&.approved?

      store = order.store
      return unless store&.auto_invoice_on_approval? && store.fiscal_configured?

      Fiscal::AuthorizeOrderInvoice.call(order)
    end
  end
end
