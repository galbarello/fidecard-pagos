require "test_helper"

class Public::LoyaltyCardsControllerTest < ActionDispatch::IntegrationTest
  test "renders public digital loyalty card with QR, points balance, active rules, and social profiles" do
    store = stores(:foo_store)
    customer = Customer.create!(
      store: store,
      name: "Camila Frecuente",
      phone: "+54 9 11 5555-7788",
      instagram_handle: "@camila.ok",
      points_balance: 320,
      visits_count: 3
    )
    LoyaltyRule.create!(
      store: store,
      name: "Efectivo 2x",
      trigger_type: "payment_provider",
      reward_type: "points_multiplier",
      reward_value: 2,
      conditions: { "providers" => [ "cash" ] }
    )
    LoyaltyTransaction.record!(customer: customer, delta: 50, transaction_type: "earn", note: "Compra tienda")

    get public_loyalty_card_url(customer.loyalty_code)
    assert_response :success
    assert_includes response.body, "Camila Frecuente"
    assert_includes response.body, "370 pts"
    assert_includes response.body, "<svg"
    assert_includes response.body, "Efectivo 2x"
    assert_includes response.body, "Instagram · @camila.ok"
    assert_includes response.body, "Compra tienda"
    assert_includes response.body, public_loyalty_card_manifest_path(customer.loyalty_code)
  end

  test "returns per-card standalone PWA manifest scoped to the customer card" do
    customer = Customer.create!(store: stores(:foo_store), name: "Camila PWA", phone: "1144445555")
    get public_loyalty_card_manifest_url(customer.loyalty_code)

    assert_response :success
    assert_equal "application/manifest+json", response.media_type
    json = JSON.parse(response.body)
    expected_path = public_loyalty_card_path(customer.loyalty_code)
    assert_equal expected_path, json["start_url"]
    assert_equal expected_path, json["scope"]
    assert_equal "standalone", json["display"]
  end

  test "returns 404 for unknown or inactive loyalty codes" do
    inactive = Customer.create!(
      store: stores(:foo_store),
      name: "Inactivo",
      phone: "1100001111",
      active: false
    )

    get public_loyalty_card_url(inactive.loyalty_code)
    assert_response :not_found

    get public_loyalty_card_url("FID-NOPE99")
    assert_response :not_found
  end
end
