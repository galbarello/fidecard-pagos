class LoyaltyRule < ApplicationRecord
  include StoreScoped

  TRIGGER_TYPES = %w[quantity day_of_week payment_provider visit_milestone].freeze
  REWARD_TYPES  = %w[points_multiplier bonus_points percent_discount fixed_discount].freeze
  DAY_NAMES     = %w[Dom Lun Mar Mié Jue Vie Sáb].freeze

  serialize :conditions, coder: JSON

  validates :name, presence: true
  validates :trigger_type, inclusion: { in: TRIGGER_TYPES }
  validates :reward_type, inclusion: { in: REWARD_TYPES }
  validates :reward_value, presence: true, numericality: { greater_than: 0 }

  scope :active, -> { where(active: true) }
  scope :ordered, -> { order(priority: :desc, id: :asc) }

  def conditions_hash
    conditions.is_a?(Hash) ? conditions : {}
  end

  def discount_rule?
    reward_type.in?(%w[percent_discount fixed_discount])
  end

  def points_rule?
    reward_type.in?(%w[points_multiplier bonus_points])
  end

  def active_at?(time = Time.current)
    return false unless active?
    return false if starts_at.present? && time < starts_at
    return false if ends_at.present? && time > ends_at

    true
  end

  def matches?(subtotal:, quantity:, payment_provider:, customer:, at: Time.current)
    return false unless active_at?(at)

    cond = conditions_hash
    case trigger_type
    when "quantity"
      min_qty = cond["min_quantity"].to_i
      min_sub = cond["min_subtotal"].to_d
      qty_ok = min_qty <= 0 || quantity.to_i >= min_qty
      sub_ok = min_sub <= 0 || subtotal.to_d >= min_sub
      (min_qty > 0 || min_sub > 0) && qty_ok && sub_ok
    when "day_of_week"
      days = Array(cond["days"]).map(&:to_i)
      days.include?(at.wday)
    when "payment_provider"
      providers = Array(cond["providers"]).map(&:to_s)
      providers.include?(payment_provider.to_s)
    when "visit_milestone"
      return false unless customer.present?

      every_n = cond["every_n_visits"].to_i
      within_days = cond["within_days"].to_i
      milestone_hit = every_n > 0 && ((customer.visits_count + 1) % every_n == 0)
      streak_hit = within_days > 0 && customer.last_visit_at.present? && customer.last_visit_at >= within_days.days.ago(at)
      milestone_hit || streak_hit
    else
      false
    end
  end

  def reward_label
    case reward_type
    when "points_multiplier"
      "#{format_decimal(reward_value)}x puntos"
    when "bonus_points"
      "+#{reward_value.to_i} pts bonus"
    when "percent_discount"
      "#{format_decimal(reward_value)}% OFF"
    when "fixed_discount"
      "$#{format('%.2f', reward_value.to_d)} OFF"
    end
  end

  def trigger_summary
    cond = conditions_hash
    case trigger_type
    when "quantity"
      parts = []
      parts << "#{cond['min_quantity']}+ unidades" if cond["min_quantity"].to_i > 0
      parts << "compra ≥ $#{cond['min_subtotal']}" if cond["min_subtotal"].to_d > 0
      parts.join(" · ")
    when "day_of_week"
      Array(cond["days"]).map { |d| DAY_NAMES[d.to_i] }.compact.join(", ")
    when "payment_provider"
      Array(cond["providers"]).map { |p| SalesController::PROVIDER_LABELS[p] || p }.join(", ")
    when "visit_milestone"
      parts = []
      parts << "Cada #{cond['every_n_visits']} visitas" if cond["every_n_visits"].to_i > 0
      parts << "Vuelve en ≤ #{cond['within_days']} días" if cond["within_days"].to_i > 0
      parts.join(" · ")
    end
  end

  private

  def format_decimal(val)
    val.to_d == val.to_i ? val.to_i.to_s : format("%.1f", val.to_d)
  end
end
