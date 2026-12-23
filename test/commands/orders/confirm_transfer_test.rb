# frozen_string_literal: true

require "test_helper"

module Orders
  class ConfirmTransferTest < ActiveSupport::TestCase
    setup do
      @store = stores(:foo_store)
      @user = users(:foo)
    end

    test "returns false when order is not an active transfer" do
      order = Order.create!(
        store: @store,
        user: @user,
        amount: 800,
        status: "pending",
        payment_provider: "cash",
        external_reference: "ORD-TR-GUARD-#{SecureRandom.hex(4)}"
      )

      assert_not ConfirmTransfer.call(order, reference: "OP-123")
      assert_equal "pending", order.reload.status
    end

    test "approves an active transfer order and records reference" do
      order = Order.create!(
        store: @store,
        user: @user,
        amount: 2400,
        status: "created",
        payment_provider: "transfer",
        external_reference: "ORD-TR-OK-#{SecureRandom.hex(4)}"
      )

      assert ConfirmTransfer.call(order, reference: "COELSA-9988")
      order.reload
      assert_equal "approved", order.status
      tx = order.transactions.last
      assert_equal "transfer_confirm", tx.action
      assert tx.success?
    end
  end
end
