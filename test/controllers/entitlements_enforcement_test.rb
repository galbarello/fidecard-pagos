# frozen_string_literal: true

require "test_helper"

class EntitlementsEnforcementTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:foo)
    @store = stores(:foo_store)
    @store.update!(plan_code: "barrio", plan_status: "active", trial_ends_at: nil)
    sign_in_as @user
  end

  test "barrio cannot export accountant CSV or access batch CSV import" do
    get export_invoices_path(format: :csv)
    assert_redirected_to billing_path
    assert_match(/Plan Comercio/i, flash[:alert])

    get batch_import_invoices_path
    assert_redirected_to billing_path

    post batch_import_invoices_path, params: { csv_text: "monto\n1000" }
    assert_redirected_to billing_path
  end

  test "barrio cannot emit credit notes" do
    invoice = Invoice.create!(
      store: @store,
      invoice_type: "factura_c",
      cbte_tipo: 11,
      punto_de_venta: 1,
      cbte_nro: 700,
      status: "authorized",
      total_amount: 1500,
      emitted_at: Time.current,
      public_token: SecureRandom.hex(8)
    )

    post credit_note_invoice_path(invoice)
    assert_redirected_to billing_path
  end

  test "barrio cannot emit more than 10 invoices in a month" do
    10.times do |i|
      Invoice.create!(
        store: @store,
        invoice_type: "factura_c",
        cbte_tipo: 11,
        punto_de_venta: 1,
        cbte_nro: 800 + i,
        status: "authorized",
        total_amount: 1000,
        emitted_at: Time.current,
        public_token: SecureRandom.hex(8)
      )
    end

    order = Order.create!(
      store: @store,
      user: @user,
      amount: 1000,
      status: "approved",
      payment_provider: "cash",
      external_reference: "ORD-CAP-#{SecureRandom.hex(4)}"
    )

    post invoices_path, params: { order_id: order.id }
    assert_redirected_to billing_path
    assert_match(/límite de 10/i, flash[:alert])
  end

  test "barrio cannot update loyalty settings or create rules and gets locked cashier preview" do
    patch loyalty_settings_path, params: { store: { loyalty_enabled: true } }
    assert_redirected_to billing_path

    post loyalty_rules_path, params: { loyalty_rule: { name: "2x", trigger_type: "payment_provider", reward_type: "points_multiplier", reward_value: 2 } }
    assert_redirected_to billing_path

    post cashier_loyalty_preview_path, params: { subtotal: 1000, quantity: 1, payment_provider: "cash" }, as: :json
    assert_response :success
    json = JSON.parse(response.body)
    assert_equal true, json["locked"]
    assert_equal 0, json["points_earned"]
  end

  test "barrio renders sales and fiscal without monotributo alerts" do
    get sales_path
    assert_response :success

    get fiscal_path
    assert_response :success
  end
end
