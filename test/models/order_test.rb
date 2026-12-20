require "test_helper"

class OrderTest < ActiveSupport::TestCase
  test "price_in_cents converts decimal amount accurately" do
    assert_equal 5000, Order.new(amount: 50).price_in_cents
    assert_equal 15075, Order.new(amount: 150.75).price_in_cents
  end

  test "rejects unsupported payment providers" do
    order = Order.new(store: stores(:foo_store), payment_provider: "paypal", amount: 50)
    assert_not order.valid?
    assert order.errors[:payment_provider].any?
  end

  test "mercado_pago_qr order only requires positive amount and renders SVG QR in mock mode" do
    order = Order.new(store: stores(:foo_store), payment_provider: "mercado_pago_qr", amount: 199.90, description: "Cafeteria")
    assert order.valid?
    order.save!
    order.purchase

    assert order.qr_active?
    assert_equal "created", order.status
    assert order.external_order_id.start_with?("ORD-MOCK-")
    assert_includes order.qr_svg, "<svg"
  end

  test "mercado_pago card order validates token and email and supports mock outcomes" do
    invalid_order = Order.new(payment_provider: "mercado_pago", amount: 100)
    assert_not invalid_order.valid?
    assert invalid_order.errors[:card_token].any?
    assert invalid_order.errors[:payer_email].any?

    approved = Order.create!(
      store: stores(:foo_store),
      payment_provider: "mercado_pago",
      amount: 100.50,
      card_token: "MOCK_APPROVED",
      payer_email: "cliente@example.com"
    )
    assert approved.purchase
    assert_equal "approved", approved.reload.status

    rejected = Order.create!(
      store: stores(:foo_store),
      payment_provider: "mercado_pago",
      amount: 100.50,
      card_token: "MOCK_REJECTED",
      payer_email: "cliente@example.com"
    )
    assert_not rejected.purchase
    assert_equal "rejected", rejected.reload.status
  end
end
