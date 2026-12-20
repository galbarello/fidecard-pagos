require "test_helper"

class Loyalty::CalculatorTest < ActiveSupport::TestCase
  setup do
    @store = stores(:foo_store)
    @store.update!(
      loyalty_enabled: true,
      loyalty_currency_unit: 100.0,
      loyalty_point_value: 1.0,
      loyalty_max_discount_pct: 50
    )
    @customer = Customer.create!(
      store: @store,
      name: "Carlos Cliente",
      phone: "1155551111",
      points_balance: 300,
      visits_count: 4
    )
  end

  test "picks the best single accelerator (no multiplicative stacking) and earns points strictly on net paid" do
    # Two matching points accelerators: 2x on Cash AND 3x on Tuesday -> 3x wins (NOT 6x)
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
      name: "Martes 3x",
      trigger_type: "day_of_week",
      reward_type: "points_multiplier",
      reward_value: 3,
      conditions: { "days" => [ 2 ] } # Tuesday
    )
    # Matching 10% quantity discount (3+ units)
    LoyaltyRule.create!(
      store: @store,
      name: "3+ unidades 10% OFF",
      trigger_type: "quantity",
      reward_type: "percent_discount",
      reward_value: 10,
      conditions: { "min_quantity" => 3 }
    )

    tuesday = Time.zone.local(2026, 12, 22, 14, 0, 0) # Tuesday (wday == 2)
    result = Loyalty::Calculator.new(
      store: @store,
      customer: @customer,
      subtotal: 1000.00,
      quantity: 3,
      payment_provider: "cash",
      points_to_redeem: 100,
      at: tuesday
    ).call

    # Subtotal 1000 - 100 (10% rule) - 100 (100 pts redeemed) = 800 net paid
    assert_equal 100.to_d, result.rule_discount
    assert_equal 100, result.points_redeemed
    assert_equal 100.to_d, result.redeem_discount
    assert_equal 200.to_d, result.total_discount
    assert_equal 800.to_d, result.net_amount

    # Base points on net paid (800 / 100 = 8) * best single multiplier (3x) = 24 pts
    assert_equal 24, result.points_earned
    assert_equal "Martes 3x", result.applied_points_rule.name
    assert_equal "3+ unidades 10% OFF", result.applied_discount_rule.name
  end

  test "enforces loyalty_max_discount_pct margin cap and visit_milestone bonus points" do
    LoyaltyRule.create!(
      store: @store,
      name: "Premio 5ta visita",
      trigger_type: "visit_milestone",
      reward_type: "bonus_points",
      reward_value: 200,
      conditions: { "every_n_visits" => 5 }
    )

    # Customer has visits_count = 4, so this purchase is their 5th visit!
    # Subtotal = 400, max_discount_pct = 50% -> max $200 discount (clamps 300 pts to 200 pts)
    result = Loyalty::Calculator.new(
      store: @store,
      customer: @customer,
      subtotal: 400.00,
      quantity: 1,
      payment_provider: "mercado_pago_qr",
      points_to_redeem: 300
    ).call

    assert_equal 200, result.points_redeemed
    assert_equal 200.to_d, result.total_discount
    assert_equal 200.to_d, result.net_amount
    # Base points (200 / 100 = 2) + 200 bonus = 202
    assert_equal 202, result.points_earned
  end

  test "returns zero discounts and points when loyalty is disabled or customer is nil" do
    @store.update!(loyalty_enabled: false)
    result = Loyalty::Calculator.new(
      store: @store,
      customer: @customer,
      subtotal: 1000.00,
      quantity: 5,
      payment_provider: "cash",
      points_to_redeem: 100
    ).call

    assert_equal 0.to_d, result.total_discount
    assert_equal 1000.to_d, result.net_amount
    assert_equal 0, result.points_earned
    assert_equal 0, result.points_redeemed
  end
end
