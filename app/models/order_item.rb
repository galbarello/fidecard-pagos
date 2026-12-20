class OrderItem < ApplicationRecord
  belongs_to :order
  belongs_to :product, optional: true

  before_validation :snapshot_product_and_subtotal

  validates :product_name, presence: true
  validates :quantity, presence: true, numericality: { only_integer: true, greater_than: 0 }
  validates :unit_price, presence: true, numericality: { greater_than_or_equal_to: 0 }
  validates :subtotal, presence: true, numericality: { greater_than_or_equal_to: 0 }

  private

  def snapshot_product_and_subtotal
    if product.present?
      # Authoritatively snapshot catalog product fields server-side to prevent client price tampering
      self.product_name = product.name
      self.ean = product.ean
      self.unit_price = product.price
    end

    if unit_price.present? && quantity.present?
      self.subtotal = (unit_price.to_d * quantity.to_i).round(2)
    end
  end
end
