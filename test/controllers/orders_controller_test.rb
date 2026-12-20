require "test_helper"

class OrdersControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:foo)
  end

  test "redirects to login when not authenticated" do
    get root_url
    assert_redirected_to login_url
  end

  test "should get new when logged in with 3 payment tabs" do
    sign_in_as(@user)
    get new_order_url
    assert_response :success
    assert_select "h1", "Pago Electrónico"
    assert_includes response.body, "QR Interoperable"
    assert_includes response.body, "Tarjeta MP"
    assert_includes response.body, "Tarjeta Local"
  end

  test "validates existing card via Validar submit" do
    sign_in_as(@user)
    card = cards(:one)
    post orders_url, params: { commit: "Validar", order: { card_number: card.card_number } }
    assert_response :success
    assert_select "input#order_first_name[value=?]", card.first_name
    assert_select "input#order_last_name[value=?]", card.last_name
  end

  test "renders new with unprocessable_content on invalid order" do
    sign_in_as(@user)
    post orders_url, params: { order: { payment_provider: "paypal", amount: "" } }
    assert_response :unprocessable_content
  end

  test "processes approved legacy order and renders success" do
    sign_in_as(@user)
    assert_difference("Order.count") do
      post orders_url, params: {
        order: {
          payment_provider: "paypal",
          card_number: "1",
          card_verification: "123",
          amount: 100,
          first_name: "Juan",
          last_name: "Perez",
          card_type: "visa",
          card_expires_on: 2.years.from_now.to_date,
          finana: 1
        }
      }
    end
    assert_response :success
    assert_includes response.body, "Transaccion Aprobada"
  end

  test "processes declined legacy order and renders failure" do
    sign_in_as(@user)
    assert_difference("Order.count") do
      post orders_url, params: {
        order: {
          payment_provider: "paypal",
          card_number: "2",
          card_verification: "123",
          amount: 100,
          first_name: "Juan",
          last_name: "Perez",
          card_type: "visa",
          card_expires_on: 2.years.from_now.to_date,
          finana: 1
        }
      }
    end
    assert_response :success
    assert_includes response.body, "Error en el proceso"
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
end
