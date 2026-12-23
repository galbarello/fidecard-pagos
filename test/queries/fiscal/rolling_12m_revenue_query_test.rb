require "test_helper"

module Fiscal
  class Rolling12mRevenueQueryTest < ActiveSupport::TestCase
    setup do
      @store = stores(:foo_store)
      @store.update!(cuit: "20-30123456-3", punto_de_venta: 2)
      @issuer = @store.primary_fiscal_issuer
    end

    test "sums authorized facturas minus credit notes within 365 days per issuer" do
      fc_recent = Fiscal::ArcaMockGateway.new.authorize!(issuer: @issuer, total_amount: 4000.00)
      Fiscal::ArcaMockGateway.new.authorize!(issuer: @issuer, total_amount: 1500.00)
      Fiscal::ArcaMockGateway.new.authorize!(
        issuer: @issuer,
        associated_invoice: fc_recent,
        invoice_type: "nota_credito_c",
        total_amount: 1200.00
      )

      # Older than 365 days -> excluded
      @store.invoices.create!(
        fiscal_issuer: @issuer,
        invoice_type: "factura_c",
        cbte_tipo: 11,
        punto_de_venta: 2,
        cbte_nro: 999,
        total_amount: 50_000.00,
        status: "authorized",
        emitted_at: 366.days.ago
      )

      # Rejected invoice -> excluded
      @store.invoices.create!(
        fiscal_issuer: @issuer,
        invoice_type: "factura_c",
        cbte_tipo: 11,
        punto_de_venta: 2,
        cbte_nro: 998,
        total_amount: 25_000.00,
        status: "rejected",
        emitted_at: Time.current
      )

      total = Fiscal::Rolling12mRevenueQuery.new(store: @store, issuer: @issuer).call
      assert_equal 4300.00.to_d, total
    end

    test "caches rolling 12m total and invalidates automatically when a new invoice is committed" do
      first = Fiscal::Rolling12mRevenueQuery.new(store: @store, issuer: @issuer).call
      assert_equal 0.to_d, first

      key = Fiscal::Rolling12mRevenueQuery.cache_key(store_id: @store.id, issuer_id: @issuer.id)
      assert_equal "0.00", Rails.cache.read(key)

      # Emitting a Factura C triggers after_commit invalidation
      Fiscal::ArcaMockGateway.new.authorize!(issuer: @issuer, total_amount: 1750.00)
      assert_nil Rails.cache.read(key)

      refreshed = Fiscal::Rolling12mRevenueQuery.new(store: @store, issuer: @issuer).call
      assert_equal 1750.00.to_d, refreshed
    end
  end
end
