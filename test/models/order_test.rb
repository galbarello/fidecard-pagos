require "test_helper"

class OrderTest < ActiveSupport::TestCase
  def valid_order(overrides = {})
    Order.new({
      store: stores(:foo_store),
      payment_provider: "paypal",
      card_number: "1",
      card_verification: "123",
      amount: 50,
      first_name: "Juan",
      last_name: "Perez",
      card_type: "visa",
      card_expires_on: 2.years.from_now.to_date,
      ip_address: "127.0.0.1"
    }.merge(overrides))
  end

  test "valid paypal order is valid" do
    assert valid_order.valid?
  end

  test "paypal order requires card_number, card_verification, and positive numeric amount" do
    order = Order.new(payment_provider: "paypal")
    assert_not order.valid?
    assert order.errors[:card_number].any?
    assert order.errors[:card_verification].any?
    assert order.errors[:amount].any?
  end

  test "validates card_verification length between 3 and 4 for paypal" do
    assert_not valid_order(card_verification: "12").valid?
    assert valid_order(card_verification: "123").valid?
    assert valid_order(card_verification: "1234").valid?
    assert_not valid_order(card_verification: "12345").valid?
  end

  test "price_in_cents converts decimal amount accurately" do
    assert_equal 5000, valid_order(amount: 50).price_in_cents
    assert_equal 15075, valid_order(amount: 150.75).price_in_cents
  end

  test "purchase succeeds with BogusGateway card 1 and creates transaction" do
    order = valid_order(card_number: "1")
    order.save!
    assert order.purchase
    assert_equal "approved", order.reload.status
    assert_equal 1, order.transactions.count
    assert order.transactions.last.success?
  end

  test "purchase fails with BogusGateway card 2 and records failed transaction" do
    order = valid_order(card_number: "2")
    order.save!
    assert_not order.purchase
    assert_equal "rejected", order.reload.status
    assert_equal 1, order.transactions.count
    assert_not order.transactions.last.success?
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
