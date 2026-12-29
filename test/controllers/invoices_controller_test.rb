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

  test "emits Nota de Credito C, subtracts from rolling 12m Monotributo total, prevents duplicates, and shows badges on /sales" do
    sign_in_as(@foo_user)
    order = Order.create!(store: @store, user: @foo_user, payment_provider: "cash", amount: 4500.00, status: "approved")

    post invoices_url(order_id: order.id)
    factura = Invoice.last
    assert_equal 4500.to_d, Fiscal::MonotributoMonitor.new(store: @store).call.invoiced_12m_total

    # /sales displays Monotributo pill and FC badge
    get sales_url
    assert_response :success
    assert_includes response.body, "FC #{factura.formatted_number}"
    assert_includes response.body, "Monotributo Cat. A"

    # Emit Nota de Credito C
    assert_difference("Invoice.count") do
      post credit_note_invoice_url(factura)
    end
    nc = Invoice.last
    assert_redirected_to invoice_url(nc)
    assert nc.credit_note?
    assert_equal 13, nc.cbte_tipo
    assert_equal factura.id, nc.associated_invoice_id
    assert_equal 4500.to_d, nc.total_amount.to_d

    # Rolling 12m Monotributo total drops back to 0
    assert_equal 0.to_d, Fiscal::MonotributoMonitor.new(store: @store).call.invoiced_12m_total

    # Duplicate credit note is prevented
    assert_no_difference("Invoice.count") do
      post credit_note_invoice_url(factura)
    end
    assert_redirected_to invoice_url(nc)

    # /sales now shows both FC and NC badges
    get sales_url
    assert_response :success
    assert_includes response.body, "NC #{nc.formatted_number}"
  end

  test "cannot emit credit note for another store invoice" do
    bar_store = stores(:bar_store)
    bar_order = Order.create!(store: bar_store, user: @bar_user, payment_provider: "cash", amount: 300.00, status: "approved")
    bar_invoice = Fiscal::ArcaMockGateway.new.authorize!(store: bar_store, order: bar_order, total_amount: 300.00)

    sign_in_as(@foo_user)
    post credit_note_invoice_url(bar_invoice)
    assert_response :not_found
  end

  test "exports accountant CSV with signed Factura C / Nota de Credito C rows, formula protection, and store isolation" do
    sign_in_as(@foo_user)
    issuer = @store.primary_fiscal_issuer

    factura = Fiscal::ArcaMockGateway.new.authorize!(
      issuer: issuer,
      total_amount: 3200.00,
      customer_name: "=SUM(A1:A2)"
    )
    nc = Fiscal::ArcaMockGateway.new.authorize!(
      issuer: issuer,
      associated_invoice: factura,
      invoice_type: "nota_credito_c",
      total_amount: 3200.00,
      customer_name: "Cliente Normal"
    )
    bar_invoice = Fiscal::ArcaMockGateway.new.authorize!(
      issuer: stores(:bar_store).primary_fiscal_issuer,
      total_amount: 9999.00,
      customer_name: "Otra Tienda"
    )

    get export_invoices_url(format: :csv)
    assert_response :success
    assert_equal "text/csv", response.media_type

    csv_body = response.body.force_encoding("UTF-8")
    assert_includes csv_body, "Fecha,Tipo,Codigo_ARCA,Punto_de_Venta,Numero,CUIT_Emisor"
    assert_includes csv_body, "3200.00"
    assert_includes csv_body, "-3200.00"
    assert_includes csv_body, factura.cae
    assert_includes csv_body, nc.cae
    assert_includes csv_body, "'=SUM(A1:A2)"
    assert_not_includes csv_body, bar_invoice.cae
  end

  test "GET /invoices/:id/thermal renders 58mm/80mm ARCA thermal ticket with QR and tenant isolation" do
    sign_in_as(@foo_user)
    factura = Fiscal::ArcaMockGateway.new.authorize!(
      issuer: @store.primary_fiscal_issuer,
      total_amount: 4500.00,
      customer_name: "Consumidor Final"
    )

    get thermal_invoice_url(factura)
    assert_response :success
    assert_includes response.body, factura.formatted_number
    assert_includes response.body, factura.cae
    assert_includes response.body, "<svg"
    assert_includes response.body, "rawbt:base64,"

    other_factura = Fiscal::ArcaMockGateway.new.authorize!(
      issuer: stores(:bar_store).primary_fiscal_issuer,
      total_amount: 1000.00,
      customer_name: "Otro"
    )
    get thermal_invoice_url(other_factura)
    assert_response :not_found
  end
end
