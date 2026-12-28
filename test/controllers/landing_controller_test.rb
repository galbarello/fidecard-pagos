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

  test "GET /hola includes mobile download section and GET /instalar renders shareable install hub" do
    get landing_url
    assert_response :success
    assert_includes response.body, "Instalá Fidecard Pagos en tu celular"
    assert_includes response.body, "<svg"

    get install_url
    assert_response :success
    assert_includes response.body, "Instalá Fidecard Pagos en tu celular"
    assert_includes response.body, "<svg"
  end

  test "GET /calculadora-monotributo renders public calculator with ARCA scales" do
    get monotributo_calculator_url
    assert_response :success
    assert_includes response.body, "Calculadora de Monotributo 12 meses"
    assert_includes response.body, "Categoría C"
  end

  test "GET /facturitas-alternativa renders comparison page and demo CTA" do
    get facturitas_alternative_url
    assert_response :success
    assert_includes response.body, "Fidecard Pagos vs. Facturitas"
    assert_includes response.body, "$14.900"
  end

  test "GET /privacidad renders Ley 25.326 policy with AAIP and 10-year ARCA disclosure" do
    get privacy_url
    assert_response :success
    assert_includes response.body, "Ley N° 25.326"
    assert_includes response.body, "AAIP"
    assert_includes response.body, "10 años"
  end

  test "GET /terminos renders Argentine Terms and Conditions with ARCA disclaimer and jurisdiction" do
    get terms_url
    assert_response :success
    assert_includes response.body, "Términos y Condiciones de Uso"
    assert_includes response.body, "verificá categorías y topes con tu contador"
    assert_includes response.body, "República Argentina"
  end
end
