# frozen_string_literal: true

require "test_helper"

module Privacy
  class ForgetCustomerTest < ActiveSupport::TestCase
    setup do
      @store = stores(:foo_store)
      @user = users(:foo)
      @customer = Customer.create!(
        store: @store,
        name: "Lucía Gómez",
        phone: "+54 9 341 555-9900",
        email: "lucia@example.com",
        document_number: "35111222",
        instagram_handle: "@lucia.rosario",
        facebook_handle: "lucia.fb",
        tiktok_handle: "@luciatok",
        notes: "Compra medialunas sin TACC"
      )
      LoyaltyTransaction.record!(customer: @customer, delta: 40, transaction_type: "earn", note: "Compra de Lucía")
      @order = Order.create!(
        store: @store,
        user: @user,
        customer: @customer,
        amount: 2000,
        status: "approved",
        payment_provider: "mercado_pago",
        card_token: "TOK-PRIV-1",
        payer_email: "lucia@example.com",
        external_reference: "ORD-PRIV-#{SecureRandom.hex(4)}"
      )
      @invoice = Invoice.create!(
        store: @store,
        order: @order,
        customer: @customer,
        invoice_type: "factura_c",
        cbte_tipo: 11,
        punto_de_venta: 1,
        cbte_nro: 950,
        status: "authorized",
        total_amount: 2000,
        emitted_at: Time.current,
        public_token: SecureRandom.hex(8)
      )
    end

    test "scrubs all non-fiscal PII, revokes loyalty_code, preserves ARCA invoice, and is idempotent" do
      old_code = @customer.loyalty_code

      res1 = ForgetCustomer.call(@customer, requested_by: "customer")
      assert res1.ok
      assert_not res1.already_anonymized
      assert_equal 1, res1.retained_invoices_count
      assert_equal "anonymize", res1.audit_log.action

      @customer.reload
      assert_equal "Cliente Anonimizado", @customer.name
      assert_match(/\Aanon-#{@customer.id}-/, @customer.phone)
      assert_nil @customer.email
      assert_nil @customer.document_number
      assert_nil @customer.instagram_handle
      assert_nil @customer.facebook_handle
      assert_nil @customer.tiktok_handle
      assert_nil @customer.notes
      assert_not @customer.active?
      assert @customer.anonymized_at.present?
      assert_not_equal old_code, @customer.loyalty_code

      assert_nil @order.reload.payer_email
      assert_equal "Movimiento anonimizado (Ley 25.326)", @customer.loyalty_transactions.last.note
      assert Invoice.exists?(@invoice.id)

      res2 = ForgetCustomer.call(@customer, requested_by: "customer")
      assert res2.ok
      assert res2.already_anonymized
      assert_nil res2.audit_log
    end
  end
end
