# frozen_string_literal: true

require "test_helper"

module Fiscal
  class AuthorizeOrderInvoiceTest < ActiveSupport::TestCase
    setup do
      @store = stores(:foo_store)
      @user = users(:foo)
      @store.update!(cuit: "20301234563", punto_de_venta: 1, arca_environment: "mock")
    end

    test "emits Factura C for an approved order and is idempotent" do
      order = Order.create!(
        store: @store,
        user: @user,
        amount: 2500,
        status: "approved",
        payment_provider: "cash",
        cash_received: 2500,
        external_reference: "ORD-AUTH-1-#{SecureRandom.hex(4)}"
      )

      res1 = AuthorizeOrderInvoice.call(order)
      assert res1.ok
      assert_not res1.already_existed
      assert_equal "authorized", res1.invoice.status

      res2 = AuthorizeOrderInvoice.call(order.reload)
      assert res2.ok
      assert res2.already_existed
      assert_equal res1.invoice.id, res2.invoice.id
    end

    test "enforces barrio 10-invoice monthly cap" do
      @store.update!(plan_code: "barrio", plan_status: "active", trial_ends_at: nil)
      10.times do |i|
        Invoice.create!(
          store: @store,
          invoice_type: "factura_c",
          cbte_tipo: 11,
          punto_de_venta: 1,
          cbte_nro: 900 + i,
          status: "authorized",
          total_amount: 1000,
          emitted_at: Time.current,
          public_token: SecureRandom.hex(8)
        )
      end

      order = Order.create!(
        store: @store,
        user: @user,
        amount: 1200,
        status: "approved",
        payment_provider: "cash",
        cash_received: 1200,
        external_reference: "ORD-CAP-CMD-#{SecureRandom.hex(4)}"
      )

      res = AuthorizeOrderInvoice.call(order)
      assert_not res.ok
      assert res.redirect_to_billing
      assert_match(/límite de 10/i, res.error)
    end
  end
end
