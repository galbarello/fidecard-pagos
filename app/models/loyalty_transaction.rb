class LoyaltyTransaction < ApplicationRecord
  include StoreScoped

  TYPES = %w[earn redeem adjust].freeze

  belongs_to :customer
  belongs_to :order, optional: true
  belongs_to :user, optional: true

  serialize :applied_rules, coder: JSON

  validates :transaction_type, inclusion: { in: TYPES }
  validates :points_delta, presence: true, numericality: { only_integer: true, other_than: 0 }
  validates :points_after, presence: true, numericality: { only_integer: true, greater_than_or_equal_to: 0 }

  scope :recent, -> { order(created_at: :desc, id: :desc) }

  # Atomically updates customer.points_balance and appends an immutable ledger entry.
  def self.record!(customer:, delta:, transaction_type:, order: nil, user: nil, discount_amount: 0, applied_rules: [], note: nil)
    delta_i = delta.to_i
    raise ArgumentError, "points_delta cannot be zero" if delta_i == 0

    customer.with_lock do
      new_balance = customer.points_balance + delta_i
      raise ArgumentError, "Saldo de puntos insuficiente" if new_balance < 0

      new_lifetime = customer.lifetime_points + (delta_i > 0 && transaction_type == "earn" ? delta_i : 0)
      customer.update_columns(
        points_balance: new_balance,
        lifetime_points: new_lifetime,
        updated_at: Time.current
      )

      create!(
        store: customer.store,
        customer: customer,
        order: order,
        user: user,
        transaction_type: transaction_type,
        points_delta: delta_i,
        points_after: new_balance,
        discount_amount: discount_amount,
        applied_rules: Array(applied_rules),
        note: note
      )
    end
  end
end
