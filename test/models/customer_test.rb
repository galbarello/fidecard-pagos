require "test_helper"

class CustomerTest < ActiveSupport::TestCase
  test "normalizes social handles, generates unique loyalty_code, and scopes phone uniqueness per store" do
    c1 = Customer.create!(
      store: stores(:foo_store),
      name: "  Ana López  ",
      phone: "+54 9 11 5555-0001",
      instagram_handle: "@ana.ok",
      facebook_handle: "ana.lopez",
      tiktok_handle: "@anatok"
    )

    assert_equal "Ana López", c1.name
    assert_equal "ana.ok", c1.instagram_handle
    assert_equal "anatok", c1.tiktok_handle
    assert c1.loyalty_code.start_with?("FID-")
    assert_equal 3, c1.social_profiles.size

    # Same phone in same store is rejected
    dup = Customer.new(store: stores(:foo_store), name: "Otra", phone: "+54 9 11 5555-0001")
    assert_not dup.valid?

    # Same phone in another store is allowed (multi-tenant isolation)
    other_store_customer = Customer.create!(store: stores(:bar_store), name: "Ana Bar", phone: "+54 9 11 5555-0001")
    assert other_store_customer.persisted?
  end

  test "LoyaltyTransaction.record! atomically updates points and blocks negative balance" do
    customer = Customer.create!(store: stores(:foo_store), name: "Pedro", phone: "1144440000")

    tx1 = LoyaltyTransaction.record!(customer: customer, delta: 150, transaction_type: "earn", note: "Compra")
    assert_equal 150, tx1.points_after
    assert_equal 150, customer.reload.points_balance
    assert_equal 150, customer.lifetime_points

    tx2 = LoyaltyTransaction.record!(customer: customer, delta: -50, transaction_type: "redeem", discount_amount: 50.0, note: "Canje")
    assert_equal 100, tx2.points_after
    assert_equal 100, customer.reload.points_balance
    assert_equal 150, customer.lifetime_points

    assert_raises(ArgumentError) do
      LoyaltyTransaction.record!(customer: customer, delta: -200, transaction_type: "redeem")
    end
    assert_equal 100, customer.reload.points_balance
  end
end
