# frozen_string_literal: true

require "test_helper"

module Privacy
  class CloseStoreAccountTest < ActiveSupport::TestCase
    test "closes store, anonymizes user and customers, blocks re-login, and preserves ARCA invoices" do
      user = User.create!(
        comercio: "Kiosco Cierre",
        nombre: "Sofía Dueña",
        username: "sofiacierre",
        email: "sofia.cierre@example.com",
        password: "secret"
      )
      store = user.store
      store.update!(transfer_alias: "sofia.mp", transfer_cvu: "0000003100099988877766", transfer_holder_name: "Sofía")
      customer = store.customers.create!(name: "Juan Cliente", phone: "3415550001")
      invoice = Invoice.create!(
        store: store,
        customer: customer,
        invoice_type: "factura_c",
        cbte_tipo: 11,
        punto_de_venta: 1,
        cbte_nro: 970,
        status: "authorized",
        total_amount: 3000,
        emitted_at: Time.current,
        public_token: SecureRandom.hex(8)
      )

      res1 = CloseStoreAccount.call(store, requested_by: "owner:#{user.id}")
      assert res1.ok
      assert_not res1.already_closed
      assert_equal 1, res1.retained_invoices_count

      store.reload
      user.reload
      customer.reload
      assert store.archived_at.present?
      assert_equal "cancelled", store.plan_status
      assert_nil store.transfer_alias
      assert user.anonymized_at.present?
      assert_equal "Usuario Anonimizado", user.nombre
      assert_nil User.authenticate("sofiacierre", "secret")
      assert customer.anonymized_at.present?
      assert Invoice.exists?(invoice.id)
      assert PrivacyAuditLog.exists?(store: store, subject_type: "Store", subject_id: store.id, action: "anonymize")

      res2 = CloseStoreAccount.call(store, requested_by: "owner:#{user.id}")
      assert res2.ok
      assert res2.already_closed
    end

    test "refuses to close the public Demo store" do
      demo_user = Demo::StoreSeeder.seed!
      res = CloseStoreAccount.call(demo_user.store, requested_by: "owner:#{demo_user.id}")
      assert_not res.ok
      assert_match(/Demo/i, res.error)
    end
  end
end
