# frozen_string_literal: true

require "test_helper"

module Products
  class BulkPriceAdjusterTest < ActiveSupport::TestCase
    setup do
      @store = stores(:foo_store)
    end

    test "increases active products by percent with ARS rounding and respects category filter" do
      p1 = @store.products.create!(name: "Yerba 1kg", price: 3000, category: "InfusionesTest", active: true)
      p2 = @store.products.create!(name: "Gaseosa", price: 1500, category: "Bebidas", active: true)
      inactive = @store.products.create!(name: "Inactivo", price: 1000, category: "InfusionesTest", active: false)

      res = BulkPriceAdjuster.call(store: @store, percent: 15, category: "InfusionesTest", round_to: 100)
      assert res.ok
      assert_equal 1, res.updated_count
      assert_equal 3500.to_d, p1.reload.price.to_d # 3000 * 1.15 = 3450 -> rounded to 100 = 3500
      assert_equal 1500.to_d, p2.reload.price.to_d
      assert_equal 1000.to_d, inactive.reload.price.to_d
    end

    test "rejects zero or out-of-range percentage" do
      res = BulkPriceAdjuster.call(store: @store, percent: 0)
      assert_not res.ok
      assert_match(/porcentaje válido/i, res.error)
    end
  end
end
