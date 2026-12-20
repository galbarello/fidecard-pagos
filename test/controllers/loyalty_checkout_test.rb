require "test_helper"

class LoyaltyCheckoutTest < ActionDispatch::IntegrationTest
  setup do
    @foo_user = users(:foo)
    @store = stores(:foo_store)
    @yerba = products(:yerba) # price: 2450.50
    @customer = Customer.create!(
      store: @store,
      name: "Martín Fiel",
      phone: "+54 9 11 7777-0001",
      points_balance: 200
    )
    LoyaltyRule.create!(
      store: @store,
      name: "Efectivo 2x",
      trigger_type: "payment_provider",
      reward_type: "points_multiplier",
      reward_value: 2,
      conditions: { "providers" => [ "cash" ] }
    )
    LoyaltyRule.create!(
      store: @store,
      name: "2+ unidades 10% OFF",
      trigger_type: "quantity",
      reward_type: "percent_discount",
      reward_value: 10,
      conditions: { "min_quantity" => 2 }
    )
  end

  test "loyalty_preview returns exact discount and accelerated points on net paid" do
    sign_in_as(@foo_user)

    post cashier_loyalty_preview_url,
         params: {
           customer_id: @customer.id,
           subtotal: "1000.00",
           quantity: 2,
           payment_provider: "cash",
           points_to_redeem: 100
         },
         as: :json

    assert_response :success
    data = JSON.parse(response.body)
    assert_equal 100.0, data["rule_discount"]
    assert_equal 100.0, data["redeem_discount"]
    assert_equal 200.0, data["total_discount"]
    assert_equal 800.0, data["net_amount"]
    assert_equal 16, data["points_earned"] # (800 / 100) * 2x
  end

  test "cash checkout with customer applies server-side discount, settles points once, and shows on LCD receipt" do
    sign_in_as(@foo_user)

    # 2x yerba = 4901.00; 10% rule = 490.10; 100 pts = 100.00; net = 4310.90; pts earned = (4310.90/100).floor * 2 = 86
    post orders_url, params: {
      order: {
        payment_provider: "cash",
        cash_received: "5000.00",
        customer_id: @customer.id,
        points_redeemed: 100,
        order_items_attributes: {
          "0" => { product_id: @yerba.id, quantity: 2 }
        }
      }
    }

    order = Order.last
    assert_redirected_to order_url(order)
    assert_equal 4901.00.to_d, order.subtotal_amount.to_d
    assert_equal 590.10.to_d, order.discount_amount.to_d
    assert_equal 4310.90.to_d, order.amount.to_d
    assert_equal 100, order.points_redeemed
    assert_equal 86, order.points_earned

    # Customer balance: 200 - 100 + 86 = 186; visits_count = 1
    @customer.reload
    assert_equal 186, @customer.points_balance
    assert_equal 1, @customer.visits_count

    # Idempotent: calling settle_loyalty_once! again does nothing
    assert_not order.settle_loyalty_once!
    assert_equal 186, @customer.reload.points_balance

    follow_redirect!
    assert_response :success
    assert_includes response.body, "Descuento Fidelidad"
    assert_includes response.body, "Martín Fiel"
    assert_includes response.body, "+86 pts"
  end

  test "cross-tenant customer_id is stripped on checkout" do
    bar_customer = Customer.create!(store: stores(:bar_store), name: "Bar Cliente", phone: "1100009999", points_balance: 500)
    sign_in_as(@foo_user)

    post orders_url, params: {
      order: {
        payment_provider: "cash",
        customer_id: bar_customer.id,
        points_redeemed: 200,
        order_items_attributes: {
          "0" => { product_id: @yerba.id, quantity: 1 }
        }
      }
    }

    order = Order.last
    assert_nil order.customer_id
    assert_equal 500, bar_customer.reload.points_balance
  end
end
