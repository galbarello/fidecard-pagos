require "test_helper"

class Public::CheckoutsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @foo_user = users(:foo)
    @yerba = products(:yerba)
  end

  test "merchant creates express_wallet order with QR + WhatsApp link and customer pays via Apple Pay" do
    sign_in_as(@foo_user)
    initial_stock = @yerba.stock_quantity

    post orders_url, params: {
      order: {
        payment_provider: "express_wallet",
        order_items_attributes: {
          "0" => { product_id: @yerba.id, quantity: 2 }
        }
      }
    }

    order = Order.last
    assert_redirected_to order_url(order)
    assert order.wallet_active?
    assert_not_nil order.public_token
    # Stock not deducted until customer approves payment
    assert_equal initial_stock, @yerba.reload.stock_quantity

    follow_redirect!
    assert_response :success
    assert_includes response.body, "<svg"
    assert_includes response.body, "https://wa.me/?text="
    assert_includes response.body, public_checkout_path(order.public_token)

    # Log out to verify customer checkout works unauthenticated
    get logout_url

    get public_checkout_url(order.public_token)
    assert_response :success
    assert_includes response.body, @yerba.name
    assert_includes response.body, "Pagar con Apple Pay"
    assert_includes response.body, "Pagar con Google Pay"

    # Customer completes payment with Apple Pay
    post confirm_public_checkout_url(order.public_token, wallet_type: "apple_pay", outcome: "approved")
    assert_redirected_to public_checkout_url(order.public_token)
    follow_redirect!
    assert_response :success
    assert_includes response.body, "¡Pago aprobado!"
    assert_includes response.body, "Apple Pay"

    order.reload
    assert_equal "approved", order.status
    assert_equal "apple_pay", order.payment_provider
    assert_equal initial_stock - 2, @yerba.reload.stock_quantity

    # Replay attempt does not double-deduct stock
    post confirm_public_checkout_url(order.public_token, wallet_type: "google_pay", outcome: "approved")
    assert_redirected_to public_checkout_url(order.public_token)
    assert_equal initial_stock - 2, @yerba.reload.stock_quantity
    assert_equal "apple_pay", order.reload.payment_provider
  end

  test "expired checkout link cannot be confirmed and unknown token returns 404" do
    order = Order.create!(
      store: stores(:foo_store),
      user: @foo_user,
      payment_provider: "express_wallet",
      amount: 100.00,
      status: "created",
      expires_at: 1.minute.ago
    )

    get public_checkout_url(order.public_token)
    assert_response :success
    assert_includes response.body, "Enlace vencido o cancelado"

    post confirm_public_checkout_url(order.public_token, wallet_type: "google_pay", outcome: "approved")
    assert_redirected_to public_checkout_url(order.public_token)
    assert_equal "created", order.reload.status

    get public_checkout_url("nonexistent-token-xyz")
    assert_response :not_found
  end
end
