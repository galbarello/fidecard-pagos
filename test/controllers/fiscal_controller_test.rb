require "test_helper"

class FiscalControllerTest < ActionDispatch::IntegrationTest
  setup do
    @foo_user = users(:foo)
  end

  test "renders /fiscal dashboard and updates store fiscal settings with Monotributo alerts" do
    sign_in_as(@foo_user)

    get fiscal_url
    assert_response :success

    cat_a_limit = Fiscal::MonotributoMonitor.scales.dig("categories", "A").to_d
    patch fiscal_settings_url, params: {
      store: {
        cuit: "20-30123456-3",
        tax_condition: "monotributo",
        monotributo_category: "A",
        fiscal_activity_type: "goods",
        punto_de_venta: 3,
        prior_12m_external_revenue: (cat_a_limit * 0.85).round(2)
      }
    }

    assert_redirected_to fiscal_url
    follow_redirect!
    assert_response :success
    assert_includes response.body, "Aviso preventivo"
    assert_equal "20301234563", stores(:foo_store).reload.cuit
    assert_equal 3, stores(:foo_store).punto_de_venta
  end

  test "rejects invalid CUIT with alert" do
    sign_in_as(@foo_user)

    patch fiscal_settings_url, params: {
      store: { cuit: "20-30123456-9" }
    }
    assert_redirected_to fiscal_url
    assert_includes flash[:alert], "CUIT"
  end
end
