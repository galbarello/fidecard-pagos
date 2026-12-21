require "test_helper"

class LandingControllerTest < ActionDispatch::IntegrationTest
  test "GET /hola renders public Argentine sales landing page with pricing and demo CTA" do
    get landing_url
    assert_response :success
    assert_includes response.body, "Tu caja, tus cobros, tus clientes frecuentes y tu Factura C"
    assert_includes response.body, "Plan Barrio"
    assert_includes response.body, "Productos ilimitados"
    assert_includes response.body, "10 Facturas C / mes"
    assert_includes response.body, "$14.900"
    assert_includes response.body, "Exportación CSV mensual"
    assert_includes response.body, "no apto para dividir una misma unidad económica"
    assert_includes response.body, "Probar Demo Interactiva"
  end

  test "GET /precios also renders the landing page publicly" do
    get pricing_url
    assert_response :success
    assert_includes response.body, "$14.900"
  end
end
