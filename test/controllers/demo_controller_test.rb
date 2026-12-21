require "test_helper"

class DemoControllerTest < ActionDispatch::IntegrationTest
  test "POST /demo/start seeds realistic Argentine demo store, signs in, and renders /demo guide" do
    post demo_start_url
    assert_redirected_to demo_url

    follow_redirect!
    assert_response :success
    assert_includes response.body, "Almacén &amp; Café Palermo"
    assert_includes response.body, "Guión de demostración"

    demo_store = Store.find_by!(slug: Demo::StoreSeeder::DEMO_STORE_SLUG)
    assert_equal 8, demo_store.products.count
    assert_equal 4, demo_store.customers.count
    assert_equal 4, demo_store.loyalty_rules.count
    assert_equal 4, demo_store.orders.count
    assert_equal 3, demo_store.invoices.count # 2 Facturas C + 1 Nota de Credito C

    # Monotributo warning is immediately active (~83% of Category A)
    monitor = Fiscal::MonotributoMonitor.new(issuer: demo_store.primary_fiscal_issuer).call
    assert_equal :warning, monitor.alert_level
  end

  test "POST /demo/reset restores demo store to factory state without affecting other stores" do
    other_store = stores(:foo_store)
    other_product_count = other_store.products.count

    post demo_start_url
    demo_store = Store.find_by!(slug: Demo::StoreSeeder::DEMO_STORE_SLUG)
    demo_store.products.first.destroy!
    assert_equal 7, demo_store.products.count

    post demo_reset_url
    assert_redirected_to demo_url
    assert_equal 8, demo_store.reload.products.count
    assert_equal other_product_count, other_store.reload.products.count
  end

  test "non-demo store cannot trigger /demo/reset" do
    sign_in_as(users(:foo))
    post demo_reset_url
    assert_redirected_to root_url
    assert_includes flash[:alert], "solo está disponible en la cuenta Demo"
  end
end
