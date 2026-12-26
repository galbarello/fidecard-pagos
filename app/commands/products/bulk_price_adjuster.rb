# frozen_string_literal: true

module Products
  # Applies a bulk percentage price adjustment (with optional category filter and ARS rounding)
  # to a Store's active catalog in a single transaction.
  class BulkPriceAdjuster
    Result = Data.define(:ok, :updated_count, :error)

    MIN_PERCENT = -90.0
    MAX_PERCENT = 500.0
    ALLOWED_ROUNDING = [ 1, 10, 50, 100 ].freeze

    def self.call(store:, percent:, category: nil, round_to: 1)
      new(store: store, percent: percent, category: category, round_to: round_to).call
    end

    def initialize(store:, percent:, category: nil, round_to: 1)
      @store = store
      @percent = percent.to_s.tr(",", ".").to_f
      @category = category.to_s.strip.presence
      step = round_to.to_i
      @round_to = ALLOWED_ROUNDING.include?(step) ? step : 1
    end

    def call
      if @percent.zero? || @percent < MIN_PERCENT || @percent > MAX_PERCENT
        return Result.new(ok: false, updated_count: 0, error: "Ingresá un porcentaje válido entre #{MIN_PERCENT.to_i}% y +#{MAX_PERCENT.to_i}% (distinto de 0).")
      end

      scope = @store.products.active
      scope = scope.where(category: @category) if @category.present?
      products = scope.to_a
      return Result.new(ok: false, updated_count: 0, error: "No hay productos activos para actualizar.") if products.empty?

      factor = BigDecimal("1") + (BigDecimal(@percent.to_s) / BigDecimal("100"))
      updated = 0

      ActiveRecord::Base.transaction do
        products.each do |product|
          raw_price = product.price.to_d * factor
          new_price = round_price(raw_price)
          new_price = BigDecimal("1.0") if new_price < BigDecimal("1.0")
          product.update!(price: new_price)
          updated += 1
        end
      end

      Result.new(ok: true, updated_count: updated, error: nil)
    end

    private

    def round_price(amount)
      return amount.round(2) if @round_to <= 1

      ((amount / @round_to).round * @round_to).to_d
    end
  end
end
