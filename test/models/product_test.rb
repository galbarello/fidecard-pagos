require "test_helper"

class ProductTest < ActiveSupport::TestCase
  test "valid product saves with unique EAN per store" do
    product = Product.new(
      store: stores(:foo_store),
      ean: "7799999000011",
      name: "Agua Mineral 1.5L",
      price: 1200.00,
      stock_quantity: 20
    )
    assert product.valid?
    assert product.save
  end

  test "enforces unique EAN within the same store but allows same EAN in another store" do
    dup_same_store = Product.new(
      store: stores(:foo_store),
      ean: products(:yerba).ean,
      name: "Duplicado",
      price: 100
    )
    assert_not dup_same_store.valid?
    assert dup_same_store.errors[:ean].any?

    same_ean_other_store = Product.new(
      store: stores(:bar_store),
      ean: "7791234567890",
      name: "Café Bar",
      price: 100
    )
    assert same_ean_other_store.valid?
  end

  test "low_stock and search scopes work accurately" do
    foo_products = stores(:foo_store).products
    assert_includes foo_products.low_stock, products(:cafe_bajo_stock)
    assert_not_includes foo_products.low_stock, products(:yerba)

    assert_equal [ products(:yerba) ], foo_products.search("7790895000997").to_a
    assert_equal [ products(:cafe_bajo_stock) ], foo_products.search("Bebidas").to_a
  end

  test "validates attached photo content type" do
    product = products(:yerba)
    product.photo.attach(
      io: StringIO.new("not an image"),
      filename: "bad.txt",
      content_type: "text/plain"
    )
    assert_not product.valid?
    assert product.errors[:photo].any?
  end
end
