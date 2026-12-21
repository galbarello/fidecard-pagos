require "test_helper"

class FiscalIssuerTest < ActiveSupport::TestCase
  setup do
    @store = stores(:foo_store)
    @store.update!(cuit: "20-30123456-3", monotributo_category: "A", punto_de_venta: 2, prior_12m_external_revenue: 0)
  end

  test "Store automatically syncs primary_fiscal_issuer on save" do
    issuer = @store.primary_fiscal_issuer
    assert issuer.persisted?
    assert issuer.primary?
    assert_equal "20301234563", issuer.cuit
    assert_equal 2, issuer.punto_de_venta
  end

  test "supports multiple independent fiscal issuers per store with separate Monotributo totals" do
    primary = @store.primary_fiscal_issuer
    secondary = @store.fiscal_issuers.create!(
      name: "Socia Cooperativa",
      cuit: "27-20123456-0",
      tax_condition: "monotributo",
      monotributo_category: "B",
      punto_de_venta: 3,
      primary: false
    )

    Fiscal::ArcaMockGateway.new.authorize!(issuer: primary, total_amount: 1000.00)
    Fiscal::ArcaMockGateway.new.authorize!(issuer: secondary, total_amount: 2500.00)

    primary_status   = Fiscal::MonotributoMonitor.new(issuer: primary).call
    secondary_status = Fiscal::MonotributoMonitor.new(issuer: secondary).call

    assert_equal 1000.to_d, primary_status.invoiced_12m_total
    assert_equal 2500.to_d, secondary_status.invoiced_12m_total
    assert_equal "A", primary_status.category
    assert_equal "B", secondary_status.category
  end

  test "encrypts ARCA private key and certificate at rest" do
    issuer = @store.primary_fiscal_issuer
    Fiscal::CsrGenerator.generate!(issuer)
    issuer.reload

    assert issuer.arca_private_key_pem.include?("BEGIN RSA PRIVATE KEY")
    raw_value = FiscalIssuer.connection.select_value(
      "SELECT arca_private_key_pem FROM fiscal_issuers WHERE id = #{issuer.id}"
    )
    assert_not_includes raw_value, "BEGIN RSA PRIVATE KEY", "Private key must be encrypted in SQLite"
  end
end
