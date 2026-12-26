# frozen_string_literal: true

require "test_helper"

module Fiscal
  class AutoAuthorizeInvoiceJobTest < ActiveSupport::TestCase
    include ActiveJob::TestHelper

    setup do
      @store = stores(:foo_store)
      @user = users(:foo)
      @store.update!(
        cuit: "20301234563",
        punto_de_venta: 1,
        arca_environment: "mock",
        auto_invoice_on_approval: true
      )
    end

    test "emits Factura C automatically when store has auto_invoice_on_approval enabled" do
      order = Order.create!(
        store: @store,
        user: @user,
        amount: 3200,
        status: "approved",
        payment_provider: "transfer",
        external_reference: "ORD-AUTO-1-#{SecureRandom.hex(4)}"
      )

      assert_difference -> { @store.invoices.authorized.count }, 1 do
        AutoAuthorizeInvoiceJob.perform_now(order.id)
      end
      assert order.reload.authorized_factura.present?
    end

    test "skips when auto_invoice_on_approval is false" do
      @store.update!(auto_invoice_on_approval: false)
      order = Order.create!(
        store: @store,
        user: @user,
        amount: 3200,
        status: "approved",
        payment_provider: "transfer",
        external_reference: "ORD-AUTO-OFF-#{SecureRandom.hex(4)}"
      )

      assert_no_difference -> { @store.invoices.count } do
        AutoAuthorizeInvoiceJob.perform_now(order.id)
      end
    end

    test "ApplyPaymentResult enqueues AutoAuthorizeInvoiceJob on approval" do
      order = Order.create!(
        store: @store,
        user: @user,
        amount: 1900,
        status: "pending",
        payment_provider: "transfer",
        external_reference: "ORD-ENQ-#{SecureRandom.hex(4)}"
      )

      result = Payments::Result.new(
        provider: "transfer",
        success: true,
        pending: false,
        status: "approved",
        status_detail: "accredited",
        message: "OK"
      )

      assert_enqueued_with(job: AutoAuthorizeInvoiceJob, args: [ order.id ]) do
        Orders::ApplyPaymentResult.call(order, result: result, action: "transfer_confirm")
      end
    end
  end
end
