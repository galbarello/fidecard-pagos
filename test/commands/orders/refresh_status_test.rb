# frozen_string_literal: true

require "test_helper"

module Orders
  class RefreshStatusTest < ActiveSupport::TestCase
    setup do
      @store = stores(:foo_store)
      @user = users(:foo)
    end

    test "no-ops for terminal orders without calling payment gateway" do
      order = Order.create!(
        store: @store,
        user: @user,
        amount: 1000,
        status: "approved",
        payment_provider: "mercado_pago_qr",
        external_reference: "ORD-REF-TERM-#{SecureRandom.hex(4)}"
      )

      Payments::Gateway.expects(:for).never
      assert_equal order, RefreshStatus.call(order)
    end

    test "no-ops for non-mercado-pago providers" do
      order = Order.create!(
        store: @store,
        user: @user,
        amount: 1000,
        status: "pending",
        payment_provider: "transfer",
        external_reference: "ORD-REF-TR-#{SecureRandom.hex(4)}"
      )

      Payments::Gateway.expects(:for).never
      assert_equal order, RefreshStatus.call(order)
    end

    test "fetches status for pending mercado pago order and records status_check" do
      order = Order.create!(
        store: @store,
        user: @user,
        amount: 1500,
        status: "pending",
        payment_provider: "mercado_pago_qr",
        external_order_id: "QR-REF-1",
        external_reference: "ORD-REF-MP-#{SecureRandom.hex(4)}"
      )

      result = RefreshStatus.call(order)
      assert_equal order, result
      assert_equal "status_check", order.transactions.reload.last.action
    end
  end
end
