require "test_helper"

class OrdersControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:foo)
  end

  test "redirects to login when not authenticated" do
    get root_url
    assert_redirected_to login_url
  end

  test "should get new when logged in with 2 payment tabs" do
    sign_in_as(@user)
    get new_order_url
    assert_response :success
    assert_select "h1", "Pago Electrónico"
    assert_includes response.body, "QR Interoperable"
    assert_includes response.body, "Tarjeta MP"
    assert_not_includes response.body, "Tarjeta Local"
  end

  test "renders new with unprocessable_content on invalid order" do
    sign_in_as(@user)
    post orders_url, params: { order: { payment_provider: "mercado_pago_qr", amount: "" } }
    assert_response :unprocessable_content
  end

  test "creates Mercado Pago Dynamic QR, renders inline SVG, polls status, and simulates approval" do
    sign_in_as(@user)
    assert_difference("Order.count") do
      post orders_url, params: {
        order: {
          payment_provider: "mercado_pago_qr",
          amount: "450.25",
          description: "Compra mostrador"
        }
      }
    end

    order = Order.last
    assert_redirected_to order_url(order)

    follow_redirect!
    assert_response :success
    assert_includes response.body, "<svg"
    assert_includes response.body, "$450.25"

    get status_order_url(order), as: :json
    assert_response :success
    status_json = JSON.parse(response.body)
    assert_equal "created", status_json["status"]
    assert_equal false, status_json["terminal"]

    post simulate_order_url(order, outcome: "approved")
    assert_redirected_to order_url(order)
    follow_redirect!
    assert_response :success
    assert_includes response.body, "Transaccion Aprobada"
  end

  test "cancels active Mercado Pago Dynamic QR" do
    sign_in_as(@user)
    post orders_url, params: {
      order: { payment_provider: "mercado_pago_qr", amount: "100.00" }
    }
    order = Order.last

    post cancel_order_url(order)
    assert_redirected_to root_url
    assert_equal "cancelled", order.reload.status
  end

  test "simulate endpoint returns forbidden when mock mode is disabled" do
    sign_in_as(@user)
    order = Order.create!(store: stores(:foo_store), payment_provider: "mercado_pago_qr", amount: 50.00, status: "created")

    MercadoPagoConfig.stubs(:mock_mode?).returns(false)
    post simulate_order_url(order, outcome: "approved")
    assert_response :forbidden
  end

  test "processes Mercado Pago Card Brick payment via JSON and HTML" do
    sign_in_as(@user)
    post orders_url,
         params: {
           order: {
             payment_provider: "mercado_pago",
             amount: "220.50",
             card_token: "MOCK_APPROVED",
             payer_email: "cliente@example.com",
             payment_method_id: "visa",
             finana: 3
           }
         },
         as: :json

    assert_response :created
    body = JSON.parse(response.body)
    assert_equal "approved", body["status"]
    assert_equal order_path(Order.last), body["redirect_url"]

    post orders_url, params: {
      order: {
        payment_provider: "mercado_pago",
        amount: "99.00",
        card_token: "MOCK_PENDING",
        payer_email: "cliente@example.com"
      }
    }
    assert_redirected_to order_url(Order.last)
    follow_redirect!
    assert_response :success
    assert_includes response.body, "Pago en proceso"
  end

  test "GET /orders/:id/thermal renders 58mm/80mm ticket with rawbt link and tenant isolation" do
    sign_in_as(users(:foo))
    order = stores(:foo_store).orders.create!(
      user: users(:foo),
      payment_provider: "cash",
      amount: 1500.00,
      cash_received: 2000.00,
      cash_change: 500.00,
      status: "approved"
    )

    get thermal_order_url(order)
    assert_response :success
    assert_includes response.body, "COMANDA / TICKET ##{order.id}"
    assert_includes response.body, "58mm"
    assert_includes response.body, "rawbt:base64,"

    get thermal_order_url(order, width: "80")
    assert_response :success
    assert_includes response.body, "Imprimir Ticket (80mm)"

    other_order = stores(:bar_store).orders.create!(
      user: users(:bar),
      payment_provider: "cash",
      amount: 500.00,
      status: "approved"
    )
    get thermal_order_url(other_order)
    assert_response :not_found
  end
end
