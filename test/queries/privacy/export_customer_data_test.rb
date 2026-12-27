# frozen_string_literal: true

require "test_helper"

module Privacy
  class ExportCustomerDataTest < ActiveSupport::TestCase
    test "exports customer PII, loyalty transactions, and retained ARCA invoices and logs audit" do
      store = stores(:foo_store)
      customer = Customer.create!(store: store, name: "Marcos Export", phone: "3415551122", instagram_handle: "@marcosexport")
      LoyaltyTransaction.record!(customer: customer, delta: 25, transaction_type: "earn", note: "Compra")
      Invoice.create!(
        store: store,
        customer: customer,
        invoice_type: "factura_c",
        cbte_tipo: 11,
        punto_de_venta: 1,
        cbte_nro: 960,
        status: "authorized",
        total_amount: 1500,
        emitted_at: Time.current,
        public_token: SecureRandom.hex(8)
      )

      data = ExportCustomerData.call(customer, requested_by: "merchant:1")

      assert_equal "Marcos Export", data.dig(:customer, :name)
      assert_equal "marcosexport", data.dig(:customer, :instagram_handle)
      assert_equal 1, data[:loyalty_transactions].size
      assert_equal 1, data[:fiscal_invoices_retained_10y].size
      assert PrivacyAuditLog.exists?(store: store, subject_type: "Customer", subject_id: customer.id, action: "access_export")
    end
  end
end
