require "test_helper"

class MultiTenancyIsolationTest < ActionDispatch::IntegrationTest
  setup do
    @foo_user = users(:foo)
    @bar_user = users(:bar)
    @bar_order = orders(:two)
  end

  test "Store A cannot view, poll status, cancel, or simulate Store B orders" do
    bar_qr = Order.create!(
      store: stores(:bar_store),
      user: @bar_user,
      payment_provider: "mercado_pago_qr",
      amount: 500.00,
      status: "created",
      external_order_id: "ORD-BAR-ISO",
      qr_data: "000201BAR"
    )

    sign_in_as(@foo_user)

    get order_url(bar_qr)
    assert_response :not_found

    get status_order_url(bar_qr), as: :json
    assert_response :not_found

    post cancel_order_url(bar_qr)
    assert_response :not_found
    assert_equal "created", bar_qr.reload.status

    post simulate_order_url(bar_qr, outcome: "approved")
    assert_response :not_found
    assert_equal "created", bar_qr.reload.status
  end

  test "sessionless webhook still reconciles Store B order without leaking across tenants" do
    bar_qr = Order.create!(
      store: stores(:bar_store),
      user: @bar_user,
      payment_provider: "mercado_pago_qr",
      amount: 750.00,
      status: "created",
      external_order_id: "ORD-BAR-WH",
      qr_data: "000201BAR"
    )

    sig = Payments::MercadoPagoWebhookVerifier.sign(
      data_id: "ORD-BAR-WH",
      request_id: "req-bar-iso",
      secret: MercadoPagoConfig.webhook_secret
    )

    perform_enqueued_jobs do
      post webhooks_mercado_pago_url,
           params: {
             type: "order",
             data: { id: "ORD-BAR-WH", status: "processed", external_reference: bar_qr.external_reference }
           },
           as: :json,
           headers: { "X-Signature" => sig, "X-Request-Id" => "req-bar-iso" }
    end

    assert_response :ok
    assert_equal "approved", bar_qr.reload.status
    assert_equal stores(:bar_store), bar_qr.store
  end
end
