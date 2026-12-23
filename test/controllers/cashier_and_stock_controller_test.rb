require "test_helper"

class CashierAndStockControllerTest < ActionDispatch::IntegrationTest
  setup do
    @foo_user = users(:foo)
    @yerba = products(:yerba)
    @bar_product = products(:bar_product)
  end

  test "cashier page lists only current store products" do
    sign_in_as(@foo_user)
    get cashier_url
    assert_response :success
    assert_includes response.body, @yerba.name
    assert_not_includes response.body, @bar_product.name
  end

  test "cash checkout with cart items deducts stock and renders itemized LCD receipt with change" do
    sign_in_as(@foo_user)
    initial_stock = @yerba.stock_quantity

    post orders_url, params: {
      order: {
        payment_provider: "cash",
        cash_received: "6000.00",
        order_items_attributes: {
          "0" => { product_id: @yerba.id, quantity: 2 }
        }
      }
    }

    order = Order.last
    assert_redirected_to order_url(order)
    assert_equal initial_stock - 2, @yerba.reload.stock_quantity
    assert_equal 1, order.stock_movements.count

    follow_redirect!
    assert_response :success
    assert_includes response.body, "2x #{@yerba.name}"
    assert_includes response.body, "Vuelto"
    assert_includes response.body, "$1099.00"
  end

  test "mercado pago QR checkout with cart items deducts stock only once upon approval" do
    sign_in_as(@foo_user)
    initial_stock = @yerba.stock_quantity

    post orders_url, params: {
      order: {
        payment_provider: "mercado_pago_qr",
        order_items_attributes: {
          "0" => { product_id: @yerba.id, quantity: 3 }
        }
      }
    }

    order = Order.last
    assert_equal "created", order.status
    # Not deducted yet while waiting for customer scan
    assert_equal initial_stock, @yerba.reload.stock_quantity

    # Simulate approval -> deducts stock
    post simulate_order_url(order, outcome: "approved")
    assert_equal "approved", order.reload.status
    assert_equal initial_stock - 3, @yerba.reload.stock_quantity

    # Duplicate approval webhook does not double-deduct
    sig = Payments::MercadoPagoWebhookVerifier.sign(
      data_id: order.external_order_id,
      request_id: "req-dup-stock",
      secret: MercadoPagoConfig.webhook_secret
    )
    perform_enqueued_jobs do
      post webhooks_mercado_pago_url,
           params: {
             type: "order",
             data: { id: order.external_order_id, status: "processed", external_reference: order.external_reference }
           },
           as: :json,
           headers: { "X-Signature" => sig, "X-Request-Id" => "req-dup-stock" }
    end

    assert_response :ok
    assert_equal initial_stock - 3, @yerba.reload.stock_quantity
  end

  test "stock restock by product_id and EAN works and isolates tenants" do
    sign_in_as(@foo_user)
    initial = @yerba.stock_quantity

    post adjust_stock_url, params: { ean: @yerba.ean, quantity: 5, movement_type: "restock", note: "Reposición EAN" }
    assert_redirected_to stock_url
    assert_equal initial + 5, @yerba.reload.stock_quantity

    # Cannot adjust another store's product
    bar_initial = @bar_product.stock_quantity
    post adjust_stock_url, params: { product_id: @bar_product.id, quantity: 10, movement_type: "restock" }
    assert_redirected_to stock_url
    assert_equal bar_initial, @bar_product.reload.stock_quantity
  end

  test "ignores client-tampered unit_price and amount for catalog products" do
    sign_in_as(@foo_user)

    post orders_url, params: {
      order: {
        payment_provider: "cash",
        amount: "0.02",
        cash_received: "5000.00",
        order_items_attributes: {
          "0" => { product_id: @yerba.id, product_name: "Hacked", unit_price: "0.01", quantity: 2 }
        }
      }
    }

    order = Order.last
    assert_redirected_to order_url(order)
    assert_equal (@yerba.price * 2).round(2), order.amount.to_d
    item = order.order_items.first
    assert_equal @yerba.price, item.unit_price.to_d
    assert_equal @yerba.name, item.product_name
  end
end
