require "securerandom"

class Store < ApplicationRecord
  has_many :users, dependent: :restrict_with_error
  has_many :orders, dependent: :destroy
  has_many :products, dependent: :destroy
  has_many :stock_movements, dependent: :destroy
  has_many :customers, dependent: :destroy
  has_many :loyalty_transactions, dependent: :destroy

  before_validation :assign_slug, on: :create

  validates :name, presence: true
  validates :slug, presence: true, uniqueness: true
  validates :currency, presence: true
  validates :locale, presence: true

  def effective_mercado_pago_pos_id
    mercado_pago_pos_id.presence || MercadoPagoConfig.pos_id
  end

  private

  def assign_slug
    return if slug.present? || name.blank?

    base = name.parameterize.presence || "store"
    candidate = base
    while Store.exists?(slug: candidate)
      candidate = "#{base}-#{SecureRandom.hex(3)}"
    end
    self.slug = candidate
  end
end
