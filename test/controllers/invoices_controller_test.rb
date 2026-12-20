require "test_helper"

class InvoicesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @foo_user = users(:foo)
    @bar_user = users(:bar)
    @store = stores(:foo_store)
    @store.update!(
      cuit: "20-30123456-3",
      tax_condition: "monotributo",
      monotributo_category: "A",
      punto_de_venta: 2,
      prior_12m_external_revenue: 0
    )
    @yerba = products(:yerba)
  end

  test "emits Factura C from approved order with CAE, ARCA QR, public /factura view, and updates Monotributo total" do
    sign_in_as(@foo_user)

    post orders_url, params: {
      order: {
        payment_provider: "cash",
        cash_received: "5000.00",
        order_items_attributes: {
          "0" => { product_id: @yerba.id, quantity: 2 }
        }
      }
    }
    order = Order.last

    assert_difference("Invoice.count") do
      post invoices_url(order_id: order.id)
    end

    invoice = Invoice.last
    assert_redirected_to invoice_url(invoice)
    assert invoice.authorized?
    assert_equal "factura_c", invoice.invoice_type
    assert_equal 11, invoice.cbte_tipo
    assert_equal 2, invoice.punto_de_venta
    assert_equal 1, invoice.cbte_nro
    assert_equal 14, invoice.cae.length
    assert invoice.arca_qr_url.start_with?("https://www.afip.gob.ar/fe/qr/?p=")

    # Rolling 12m Monotributo total now includes this invoice
    monitor = Fiscal::MonotributoMonitor.new(store: @store).call
    assert_equal order.amount.to_d, monitor.invoiced_12m_total

    # Public /factura/:token view works unauthenticated
    get logout_url
    get public_invoice_url(invoice.public_token)
    assert_response :success
    assert_includes response.body, invoice.formatted_number
    assert_includes response.body, invoice.cae
    assert_includes response.body, "<svg"
  end

  test "blocks emission without explicit confirmation when exclusion_risk is active" do
    cat_k_limit = Fiscal::MonotributoMonitor.scales.dig("categories", "K").to_d
    @store.update!(monotributo_category: "K", prior_12m_external_revenue: (cat_k_limit * 0.95).round(2))

    sign_in_as(@foo_user)
    order = Order.create!(store: @store, user: @foo_user, payment_provider: "cash", amount: 500.00, status: "approved")

    assert_no_difference("Invoice.count") do
      post invoices_url(order_id: order.id)
    end
    assert_redirected_to order_url(order)

    assert_difference("Invoice.count") do
      post invoices_url(order_id: order.id), params: { confirm_exclusion_risk: "1" }
    end
    assert_redirected_to invoice_url(Invoice.last)
  end

  test "isolates invoices strictly per store" do
    bar_order = Order.create!(store: stores(:bar_store), user: @bar_user, payment_provider: "cash", amount: 200.00, status: "approved")
    sign_in_as(@foo_user)

    post invoices_url(order_id: bar_order.id)
    assert_response :not_found
  end
end
