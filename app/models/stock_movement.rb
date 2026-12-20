class StockMovement < ApplicationRecord
  include StoreScoped

  TYPES = %w[sale restock adjustment return].freeze

  belongs_to :product
  belongs_to :order, optional: true
  belongs_to :user, optional: true

  validates :movement_type, inclusion: { in: TYPES }
  validates :quantity_delta, presence: true, numericality: { only_integer: true, other_than: 0 }
  validates :stock_after, presence: true, numericality: { only_integer: true }

  scope :recent, -> { order(created_at: :desc, id: :desc) }

  # Atomically updates product.stock_quantity and appends an immutable ledger entry.
  # Allows zero/negative stock on sales (store policy) while keeping exact audit history.
  def self.record!(product:, delta:, movement_type:, user: nil, order: nil, note: nil)
    delta_i = delta.to_i
    raise ArgumentError, "quantity_delta cannot be zero" if delta_i == 0

    product.with_lock do
      new_stock = product.stock_quantity + delta_i
      product.update_columns(stock_quantity: new_stock, updated_at: Time.current)

      create!(
        store: product.store,
        product: product,
        order: order,
        user: user,
        movement_type: movement_type,
        quantity_delta: delta_i,
        stock_after: new_stock,
        note: note
      )
    end
  end
end
