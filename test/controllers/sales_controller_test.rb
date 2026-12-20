require "test_helper"

class SalesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @foo_user = users(:foo)
    @bar_user = users(:bar)
    @yerba = products(:yerba)
    Order.unscoped.where(store: stores(:foo_store)).destroy_all
  end

  test "redirects to login when unauthenticated" do
    get sales_url
    assert_redirected_to login_url
  end

  test "shows daily totals, breakdown by payment provider, and excludes pending orders from revenue" do
    sign_in_as(@foo_user)

    # 1. Approved Cash order (2x yerba = 4901.00)
    post orders_url, params: {
      order: {
        payment_provider: "cash",
        cash_received: "5000.00",
        order_items_attributes: {
          "0" => { product_id: @yerba.id, quantity: 2 }
        }
      }
    }
    cash_order = Order.last
    assert_equal "approved", cash_order.status

    # 2. Approved Mercado Pago QR order (1000.00)
    post orders_url, params: {
      order: {
        payment_provider: "mercado_pago_qr",
        amount: "1000.00",
        description: "Venta QR directa"
      }
    }
    qr_order = Order.last
    post simulate_order_url(qr_order, outcome: "approved")
    assert_equal "approved", qr_order.reload.status

    # 3. Pending Mercado Pago QR order (500.00) -> should NOT be included in total revenue
    post orders_url, params: {
      order: {
        payment_provider: "mercado_pago_qr",
        amount: "500.00",
        description: "QR pendiente"
      }
    }
    pending_order = Order.last
    assert_equal "created", pending_order.status

    get sales_url
    assert_response :success
    assert_includes response.body, "$5901.00"
    assert_includes response.body, "1 pendiente(s)"
    assert_includes response.body, "Venta QR directa"
    assert_includes response.body, "##{cash_order.id}"
    assert_includes response.body, "##{qr_order.id}"
    assert_includes response.body, "##{pending_order.id}"
  end

  test "filters sales by date and falls back to today on invalid date" do
    sign_in_as(@foo_user)

    yesterday_order = Order.create!(
      store: stores(:foo_store),
      user: @foo_user,
      payment_provider: "cash",
      amount: 750,
      cash_received: 750,
      cash_change: 0,
      status: "approved",
      description: "Venta de ayer",
      created_at: 1.day.ago
    )

    get sales_url(date: 1.day.ago.to_date.iso8601)
    assert_response :success
    assert_includes response.body, "$750.00"
    assert_includes response.body, "Venta de ayer"
    assert_includes response.body, "##{yesterday_order.id}"

    get sales_url(date: "not-a-date")
    assert_response :success
    assert_not_includes response.body, "Venta de ayer"
  end

  test "isolates daily sales strictly by store" do
    Order.create!(
      store: stores(:bar_store),
      user: @bar_user,
      payment_provider: "cash",
      amount: 9999,
      cash_received: 10000,
      cash_change: 1,
      status: "approved",
      description: "Venta secreta tienda Bar"
    )

    sign_in_as(@foo_user)
    get sales_url
    assert_response :success
    assert_not_includes response.body, "Venta secreta tienda Bar"
    assert_not_includes response.body, "$9999.00"
  end
end
