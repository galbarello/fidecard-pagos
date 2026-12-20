require "test_helper"

class LoyaltyControllerTest < ActionDispatch::IntegrationTest
  setup do
    @foo_user = users(:foo)
    @bar_user = users(:bar)
  end

  test "updates store loyalty settings and creates, toggles, and deletes accelerator rules" do
    sign_in_as(@foo_user)

    get loyalty_url
    assert_response :success

    patch loyalty_settings_url, params: {
      store: {
        loyalty_enabled: true,
        loyalty_currency_unit: 50,
        loyalty_point_value: 2.0,
        loyalty_max_discount_pct: 40
      }
    }
    assert_redirected_to loyalty_url
    assert_equal 50.to_d, stores(:foo_store).reload.loyalty_currency_unit
    assert_equal 40, stores(:foo_store).loyalty_max_discount_pct

    assert_difference("LoyaltyRule.count") do
      post loyalty_rules_url, params: {
        loyalty_rule: {
          name: "Efectivo 2x",
          trigger_type: "payment_provider",
          reward_type: "points_multiplier",
          reward_value: 2,
          providers: [ "cash", "transfer" ]
        }
      }
    end
    rule = LoyaltyRule.last
    assert_equal [ "cash", "transfer" ], rule.conditions["providers"]
    assert rule.active?

    post toggle_loyalty_rule_url(rule)
    assert_redirected_to loyalty_url
    assert_not rule.reload.active?

    assert_difference("LoyaltyRule.count", -1) do
      delete loyalty_rule_url(rule)
    end
    assert_redirected_to loyalty_url
  end

  test "isolates loyalty rules strictly per store" do
    bar_rule = LoyaltyRule.create!(
      store: stores(:bar_store),
      name: "Promo Secreta Bar",
      trigger_type: "quantity",
      reward_type: "percent_discount",
      reward_value: 15,
      conditions: { "min_quantity" => 2 }
    )

    sign_in_as(@foo_user)

    get loyalty_url
    assert_response :success
    assert_not_includes response.body, "Promo Secreta Bar"

    post toggle_loyalty_rule_url(bar_rule)
    assert_response :not_found

    delete loyalty_rule_url(bar_rule)
    assert_response :not_found
    assert LoyaltyRule.exists?(bar_rule.id)
  end
end
