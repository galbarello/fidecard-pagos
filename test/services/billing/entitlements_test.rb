# frozen_string_literal: true

require "test_helper"

module Billing
  class EntitlementsTest < ActiveSupport::TestCase
    test "new merchant store defaults to 30-day comercio trial" do
      store = Store.create!(name: "Nuevo Almacén")

      assert_equal "comercio", store.plan_code
      assert_equal "trialing", store.plan_status
      assert store.trial_ends_at.present?
      assert_equal "comercio", store.entitlements.effective_plan_code
      assert store.entitlements.trialing?
      assert_not store.entitlements.trial_expired?
      assert store.entitlements.trial_days_remaining >= 29
      assert store.entitlements.allows?(:loyalty_program)
      assert store.entitlements.allows?(:accountant_csv_export)
      assert_nil store.entitlements.monthly_invoices_limit
    end

    test "expired trial falls back to barrio free tier" do
      store = Store.create!(
        name: "Prueba Vencida",
        plan_code: "comercio",
        plan_status: "trialing",
        trial_ends_at: 2.days.ago
      )

      entitlements = store.entitlements
      assert entitlements.trial_expired?
      assert_not entitlements.trialing?
      assert_equal 0, entitlements.trial_days_remaining
      assert_equal "barrio", entitlements.effective_plan_code
      assert_not entitlements.allows?(:loyalty_program)
      assert_not entitlements.allows?(:accountant_csv_export)
      assert_equal 10, entitlements.monthly_invoices_limit
    end

    test "barrio enforces 10-invoice monthly cap and ignores older invoices" do
      store = Store.create!(
        name: "Kiosco Barrio",
        plan_code: "barrio",
        plan_status: "active",
        trial_ends_at: nil
      )

      10.times do |i|
        Invoice.create!(
          store: store,
          invoice_type: "factura_c",
          cbte_tipo: 11,
          punto_de_venta: 1,
          cbte_nro: i + 1,
          status: "authorized",
          total_amount: 1000,
          emitted_at: Time.current,
          public_token: SecureRandom.hex(8)
        )
      end

      # Old month invoice should not count against current month quota
      Invoice.create!(
        store: store,
        invoice_type: "factura_c",
        cbte_tipo: 11,
        punto_de_venta: 1,
        cbte_nro: 99,
        status: "authorized",
        total_amount: 1000,
        emitted_at: 2.months.ago,
        public_token: SecureRandom.hex(8)
      )

      entitlements = store.entitlements
      assert_equal 10, entitlements.monthly_invoices_used
      assert_equal 0, entitlements.monthly_invoices_remaining
      assert_not entitlements.can_emit_invoice?
    end

    test "plan_overrides can unlock features and raise limits" do
      store = Store.create!(
        name: "Barrio Pilot",
        plan_code: "barrio",
        plan_status: "active",
        plan_overrides: {
          "loyalty_program" => true,
          "monthly_invoices_limit" => 25
        }
      )

      entitlements = store.entitlements
      assert entitlements.allows?(:loyalty_program)
      assert_not entitlements.allows?(:accountant_csv_export)
      assert_equal 25, entitlements.monthly_invoices_limit
      assert entitlements.can_emit_invoice?
    end

    test "cooperativa allows multiple fiscal issuers up to limit" do
      store = Store.create!(
        name: "Feria Coop",
        plan_code: "cooperativa",
        plan_status: "active"
      )

      entitlements = store.entitlements
      assert entitlements.allows?(:multi_cuit_coop)
      assert_equal 10, entitlements.limit_for(:max_fiscal_issuers)
      assert entitlements.can_add_fiscal_issuer?
    end

    test "plan_days_remaining and plan_expiring_soon? detect upcoming paid plan expiry" do
      expiring_store = Store.create!(
        name: "Comercio Por Vencer",
        plan_code: "comercio",
        plan_status: "active",
        plan_expires_at: 4.days.from_now
      )
      assert_equal 4, expiring_store.entitlements.plan_days_remaining
      assert expiring_store.entitlements.plan_expiring_soon?

      healthy_store = Store.create!(
        name: "Comercio Al Día",
        plan_code: "comercio",
        plan_status: "active",
        plan_expires_at: 10.days.from_now
      )
      assert_equal 10, healthy_store.entitlements.plan_days_remaining
      assert_not healthy_store.entitlements.plan_expiring_soon?

      barrio_store = Store.create!(
        name: "Barrio Gratis",
        plan_code: "barrio",
        plan_status: "active",
        plan_expires_at: 2.days.from_now
      )
      assert_nil barrio_store.entitlements.plan_days_remaining
      assert_not barrio_store.entitlements.plan_expiring_soon?
    end

    test "barrio limits active cashiers to 1 while comercio allows unlimited cashiers" do
      barrio_store = Store.create!(name: "Barrio Cajeros", plan_code: "barrio", plan_status: "active")
      assert_equal 1, barrio_store.entitlements.max_cashiers
      assert barrio_store.entitlements.can_add_cashier?

      barrio_store.users.create!(
        comercio: barrio_store.name,
        nombre: "Cajero 1",
        username: "cajero_barrio_1",
        email: "cajero1@barrio.test",
        password: "secret",
        password_confirmation: "secret",
        role: "cashier"
      )
      assert_equal 1, barrio_store.entitlements.active_cashiers_count
      assert_not barrio_store.entitlements.can_add_cashier?

      comercio_store = Store.create!(name: "Comercio Cajeros", plan_code: "comercio", plan_status: "active")
      assert_nil comercio_store.entitlements.max_cashiers
      assert comercio_store.entitlements.can_add_cashier?
    end
  end
end
