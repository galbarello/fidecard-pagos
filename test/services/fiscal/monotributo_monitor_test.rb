require "test_helper"

class Fiscal::MonotributoMonitorTest < ActiveSupport::TestCase
  setup do
    @store = stores(:foo_store)
    @store.update!(
      cuit: "20-30123456-3",
      tax_condition: "monotributo",
      monotributo_category: "A",
      fiscal_activity_type: "goods",
      punto_de_venta: 2,
      prior_12m_external_revenue: 0,
      monotributo_warn_pct: 75,
      monotributo_critical_pct: 90
    )
  end

  test "validates Argentine CUIT Modulo-11 checksum and normalizes formatting" do
    assert_equal "20301234563", @store.cuit
    assert_equal "20-30123456-3", @store.formatted_cuit

    @store.cuit = "20-30123456-9"
    assert_not @store.valid?
    assert @store.errors[:cuit].any?
  end

  test "triggers warning at 75%, critical at 90%, category_exceeded at 100%, and exclusion_risk near Cat K" do
    cat_a_limit = Fiscal::MonotributoMonitor.scales.dig("categories", "A").to_d
    cat_k_limit = Fiscal::MonotributoMonitor.scales.dig("categories", "K").to_d

    # Below 75% -> :none
    @store.update!(prior_12m_external_revenue: (cat_a_limit * 0.50).round(2))
    assert_equal :none, Fiscal::MonotributoMonitor.new(store: @store).call.alert_level

    # 80% -> :warning
    @store.update!(prior_12m_external_revenue: (cat_a_limit * 0.80).round(2))
    warn_status = Fiscal::MonotributoMonitor.new(store: @store).call
    assert_equal :warning, warn_status.alert_level
    assert_not warn_status.requires_confirmation

    # 92% -> :critical
    @store.update!(prior_12m_external_revenue: (cat_a_limit * 0.92).round(2))
    assert_equal :critical, Fiscal::MonotributoMonitor.new(store: @store).call.alert_level

    # 102% of Cat A -> :category_exceeded (suggests Cat B)
    @store.update!(prior_12m_external_revenue: (cat_a_limit * 1.02).round(2))
    exceeded = Fiscal::MonotributoMonitor.new(store: @store).call
    assert_equal :category_exceeded, exceeded.alert_level
    assert_equal "B", exceeded.suggested_category

    # 93% of Cat K -> :exclusion_risk + requires_confirmation
    @store.update!(monotributo_category: "K", prior_12m_external_revenue: (cat_k_limit * 0.93).round(2))
    exclusion = Fiscal::MonotributoMonitor.new(store: @store).call
    assert_equal :exclusion_risk, exclusion.alert_level
    assert exclusion.requires_confirmation
  end

  test "flags unit_price_exceeded exclusion risk for goods above ARCA max unit price" do
    max_unit = Fiscal::MonotributoMonitor.scales.fetch("max_unit_price_goods").to_d
    status = Fiscal::MonotributoMonitor.new(store: @store, pending_amount: max_unit + 1000, max_item_unit_price: max_unit + 1000).call
    assert status.unit_price_exceeded
    assert_equal :exclusion_risk, status.alert_level
    assert status.requires_confirmation
  end
end
