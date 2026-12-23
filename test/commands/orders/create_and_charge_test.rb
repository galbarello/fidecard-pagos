require "test_helper"

module Orders
  class CreateAndChargeTest < ActiveSupport::TestCase
    setup do
      @store = stores(:foo_store)
      @user = users(:foo)
      @yerba = products(:yerba)
      @customer = @store.customers.create!(name: "Cliente Command", phone: "+54 9 11 5555-8888")
    end

    test "explicitly computes cart total, applies loyalty discount & points, deducts stock, and charges cash" do
      initial_stock = @yerba.stock_quantity

      outcome = Orders::CreateAndCharge.new(
        store: @store,
        user: @user,
        ip_address: "127.0.0.1",
        params: {
          payment_provider: "cash",
          cash_received: "6000.00",
          customer_id: @customer.id,
          order_items_attributes: {
            "0" => { product_id: @yerba.id, quantity: 2 }
          }
        }
      ).call

      assert outcome.saved
      assert outcome.success
      order = outcome.order.reload
      assert_equal "approved", order.status
      assert_equal (@yerba.price * 2).round(2), order.amount.to_d
      assert_equal initial_stock - 2, @yerba.reload.stock_quantity
      assert_not_nil order.stock_deducted_at
      assert_not_nil order.loyalty_settled_at
      assert order.points_earned > 0
      assert_equal 1, @customer.reload.visits_count
    end

    test "returns saved: false when validation fails without calling gateway" do
      outcome = Orders::CreateAndCharge.new(
        store: @store,
        user: @user,
        params: { payment_provider: "cash", amount: 0 }
      ).call

      assert_not outcome.saved
      assert_not outcome.success
      assert outcome.order.errors[:amount].any?
    end
  end
end
