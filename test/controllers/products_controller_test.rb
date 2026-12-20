require "test_helper"

class ProductsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @foo_user = users(:foo)
    @yerba = products(:yerba)
    @bar_product = products(:bar_product)
  end

  test "redirects when unauthenticated" do
    get products_url
    assert_redirected_to login_url
  end

  test "lists only current store products and supports search" do
    sign_in_as(@foo_user)
    get products_url
    assert_response :success
    assert_includes response.body, @yerba.name
    assert_not_includes response.body, @bar_product.name

    get products_url(q: "Café")
    assert_response :success
    assert_includes response.body, products(:cafe_bajo_stock).name
    assert_not_includes response.body, @yerba.name
  end

  test "creates product with uploaded PNG photo and retrieves via EAN lookup" do
    sign_in_as(@foo_user)
    photo = fixture_file_upload(Rails.root.join("public/icon.png"), "image/png")

    assert_difference("Product.count") do
      post products_url, params: {
        product: {
          ean: "7790001112223",
          name: "Alfajor Chocolate",
          price: "1350.50",
          stock_quantity: 15,
          min_stock_threshold: 5,
          category: "Kiosco",
          photo: photo
        }
      }
    end

    created = Product.last
    assert_equal stores(:foo_store), created.store
    assert created.photo.attached?
    assert_redirected_to product_url(created)

    get lookup_products_url(ean: "7790001112223"), as: :json
    assert_response :success
    data = JSON.parse(response.body)
    assert_equal "Alfajor Chocolate", data["name"]
    assert_equal 1350.5, data["price"]
    assert data["photo_url"].present?
  end

  test "lookup returns 404 for unknown EAN or other store EAN" do
    sign_in_as(@foo_user)
    get lookup_products_url(ean: "0000000000000"), as: :json
    assert_response :not_found
  end

  test "blocks cross-tenant access to another store product" do
    sign_in_as(@foo_user)

    get product_url(@bar_product)
    assert_response :not_found

    patch product_url(@bar_product), params: { product: { name: "Hacked" } }
    assert_response :not_found

    assert_no_difference("Product.count") do
      delete product_url(@bar_product)
    end
    assert_response :not_found
  end

  test "paginates products list across multiple pages" do
    sign_in_as(@foo_user)
    26.times do |i|
      Product.create!(
        store: stores(:foo_store),
        name: format("Producto Paginado %02d", i),
        price: 100 + i
      )
    end

    get products_url
    assert_response :success
    assert_includes response.body, "Página 1 de 2"
    assert_includes response.body, "Siguiente →"

    get products_url(page: 2)
    assert_response :success
    assert_includes response.body, "Página 2 de 2"
    assert_includes response.body, "← Anterior"
  end
end
