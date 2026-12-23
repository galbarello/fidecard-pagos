require "securerandom"

class Store < ApplicationRecord
  TAX_CONDITIONS         = %w[monotributo responsable_inscripto exento].freeze
  MONOTRIBUTO_CATEGORIES = %w[A B C D E F G H I J K].freeze
  FISCAL_ACTIVITY_TYPES  = %w[goods services].freeze
  ARCA_ENVIRONMENTS      = %w[mock homologacion produccion].freeze
  PLAN_CODES             = %w[barrio comercio cooperativa].freeze
  PLAN_STATUSES          = %w[trialing active past_due cancelled].freeze

  attribute :plan_code, :string, default: "comercio"
  attribute :plan_status, :string, default: "trialing"

  serialize :plan_overrides, coder: JSON

  has_many :users, dependent: :restrict_with_error
  has_many :orders, dependent: :destroy
  has_many :products, dependent: :destroy
  has_many :stock_movements, dependent: :destroy
  has_many :customers, dependent: :destroy
  has_many :loyalty_transactions, dependent: :destroy
  has_many :loyalty_rules, dependent: :destroy
  has_many :fiscal_issuers, dependent: :destroy
  has_many :invoices, dependent: :destroy

  before_validation :assign_slug, on: :create
  before_validation :assign_default_plan, on: :create
  before_validation :normalize_cuit
  after_save :sync_primary_fiscal_issuer
  after_save :clear_entitlements_cache

  validates :name, presence: true
  validates :slug, presence: true, uniqueness: true
  validates :currency, presence: true
  validates :locale, presence: true
  validates :loyalty_currency_unit, numericality: { greater_than: 0 }
  validates :loyalty_point_value, numericality: { greater_than_or_equal_to: 0 }
  validates :loyalty_max_discount_pct, numericality: { only_integer: true, in: 0..100 }
  validates :tax_condition, inclusion: { in: TAX_CONDITIONS }
  validates :monotributo_category, inclusion: { in: MONOTRIBUTO_CATEGORIES }
  validates :fiscal_activity_type, inclusion: { in: FISCAL_ACTIVITY_TYPES }
  validates :arca_environment, inclusion: { in: ARCA_ENVIRONMENTS }
  validates :plan_code, inclusion: { in: PLAN_CODES }
  validates :plan_status, inclusion: { in: PLAN_STATUSES }
  validates :punto_de_venta, numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: 99_999 }
  validates :prior_12m_external_revenue, numericality: { greater_than_or_equal_to: 0 }
  validates :monotributo_warn_pct, numericality: { only_integer: true, in: 50..99 }
  validates :monotributo_critical_pct, numericality: { only_integer: true, in: 60..100 }
  validate :validate_cuit_format, if: -> { cuit.present? }

  def effective_mercado_pago_pos_id
    mercado_pago_pos_id.presence || MercadoPagoConfig.pos_id
  end

  def monotributo?
    tax_condition == "monotributo"
  end

  def fiscal_configured?
    cuit.present? && punto_de_venta.to_i > 0
  end

  def entitlements
    @entitlements ||= Billing::Entitlements.new(self)
  end

  def reload(*)
    @entitlements = nil
    super
  end

  def formatted_cuit
    return nil unless cuit.present? && cuit.length == 11

    "#{cuit[0, 2]}-#{cuit[2, 8]}-#{cuit[10]}"
  end

  def primary_fiscal_issuer
    fiscal_issuers.primary_first.first || fiscal_issuers.create!(
      name: name,
      cuit: cuit,
      tax_condition: tax_condition,
      monotributo_category: monotributo_category,
      fiscal_activity_type: fiscal_activity_type,
      punto_de_venta: punto_de_venta,
      prior_12m_external_revenue: prior_12m_external_revenue,
      monotributo_warn_pct: monotributo_warn_pct,
      monotributo_critical_pct: monotributo_critical_pct,
      arca_environment: arca_environment,
      primary: true,
      active: true
    )
  end

  private

  FISCAL_SYNC_ATTRIBUTES = %w[
    name cuit tax_condition monotributo_category fiscal_activity_type
    punto_de_venta prior_12m_external_revenue monotributo_warn_pct
    monotributo_critical_pct arca_environment
  ].freeze

  def sync_primary_fiscal_issuer
    return unless (saved_changes.keys & FISCAL_SYNC_ATTRIBUTES).any? || fiscal_issuers.none?

    issuer = fiscal_issuers.primary_first.first
    attrs = {
      name: name,
      cuit: cuit,
      tax_condition: tax_condition,
      monotributo_category: monotributo_category,
      fiscal_activity_type: fiscal_activity_type,
      punto_de_venta: punto_de_venta,
      prior_12m_external_revenue: prior_12m_external_revenue,
      monotributo_warn_pct: monotributo_warn_pct,
      monotributo_critical_pct: monotributo_critical_pct,
      arca_environment: arca_environment
    }
    if issuer
      issuer.update!(attrs)
    else
      fiscal_issuers.create!(attrs.merge(primary: true, active: true))
    end
  end

  def normalize_cuit
    cleaned = cuit.to_s.gsub(/\D/, "")
    self.cuit = cleaned.presence
  end

  def validate_cuit_format
    unless cuit.match?(/\A\d{11}\z/) && valid_cuit_checksum?(cuit)
      errors.add(:cuit, "no es un CUIT argentino válido (11 dígitos con dígito verificador)")
    end
  end

  def valid_cuit_checksum?(digits)
    weights = [ 5, 4, 3, 2, 7, 6, 5, 4, 3, 2 ]
    sum = weights.each_with_index.sum { |w, i| digits[i].to_i * w }
    mod = 11 - (sum % 11)
    expected = case mod
    when 11 then 0
    when 10 then 9
    else mod
    end
    digits[10].to_i == expected
  end

  def assign_default_plan
    self.trial_ends_at ||= 30.days.from_now if plan_status == "trialing"
  end

  def clear_entitlements_cache
    @entitlements = nil
  end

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
