# frozen_string_literal: true

require "test_helper"

module Orders
  class CancelTest < ActiveSupport::TestCase
    setup do
      @store = stores(:foo_store)
      @user = users(:foo)
    end

    test "returns false when order is not in a cancellable active state" do
      order = Order.create!(
        store: @store,
        user: @user,
        amount: 500,
        status: "approved",
        payment_provider: "cash",
        external_reference: "ORD-CANCEL-1-#{SecureRandom.hex(4)}"
      )

      assert_not Cancel.call(order)
      assert_equal "approved", order.reload.status
    end

    test "cancels an active pending QR order and records cancel transaction" do
      order = Order.create!(
        store: @store,
        user: @user,
        amount: 1200,
        status: "created",
        payment_provider: "mercado_pago_qr",
        external_order_id: "QR-MOCK-123",
        qr_data: "000201010212MOCK",
        external_reference: "ORD-CANCEL-QR-#{SecureRandom.hex(4)}"
      )

      assert Cancel.call(order)
      order.reload
      assert_equal "cancelled", order.status
      assert_equal "cancel", order.transactions.last.action
    end

    test "cancels an active pending transfer order" do
      order = Order.create!(
        store: @store,
        user: @user,
        amount: 950,
        status: "created",
        payment_provider: "transfer",
        external_reference: "ORD-CANCEL-TR-#{SecureRandom.hex(4)}"
      )

      assert Cancel.call(order)
      assert_equal "cancelled", order.reload.status
    end
  end
end
