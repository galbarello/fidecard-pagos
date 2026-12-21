class FiscalIssuer < ApplicationRecord
  include StoreScoped

  TAX_CONDITIONS         = Store::TAX_CONDITIONS
  MONOTRIBUTO_CATEGORIES = Store::MONOTRIBUTO_CATEGORIES
  FISCAL_ACTIVITY_TYPES  = Store::FISCAL_ACTIVITY_TYPES
  ARCA_ENVIRONMENTS      = Store::ARCA_ENVIRONMENTS

  has_many :invoices, dependent: :nullify

  encrypts :arca_cert_pem
  encrypts :arca_private_key_pem
  encrypts :arca_ta_token
  encrypts :arca_ta_sign

  before_validation :normalize_cuit
  before_validation :assign_default_name, on: :create

  validates :name, presence: true
  validates :tax_condition, inclusion: { in: TAX_CONDITIONS }
  validates :monotributo_category, inclusion: { in: MONOTRIBUTO_CATEGORIES }
  validates :fiscal_activity_type, inclusion: { in: FISCAL_ACTIVITY_TYPES }
  validates :arca_environment, inclusion: { in: ARCA_ENVIRONMENTS }
  validates :punto_de_venta, numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: 99_999 }
  validates :prior_12m_external_revenue, numericality: { greater_than_or_equal_to: 0 }
  validates :monotributo_warn_pct, numericality: { only_integer: true, in: 50..99 }
  validates :monotributo_critical_pct, numericality: { only_integer: true, in: 60..100 }
  validates :cuit, uniqueness: { scope: :store_id }, allow_nil: true
  validate :validate_cuit_format, if: -> { cuit.present? }

  scope :active, -> { where(active: true) }
  scope :primary_first, -> { order(primary: :desc, id: :asc) }

  def monotributo?
    tax_condition == "monotributo"
  end

  def fiscal_configured?
    cuit.present? && punto_de_venta.to_i > 0
  end

  def formatted_cuit
    return nil unless cuit.present? && cuit.length == 11

    "#{cuit[0, 2]}-#{cuit[2, 8]}-#{cuit[10]}"
  end

  def arca_key_generated?
    arca_private_key_pem.present?
  end

  def arca_credentials_ready?
    fiscal_configured? && arca_private_key_pem.present? && arca_cert_pem.present?
  end

  def arca_ta_valid?(buffer: 15.minutes)
    arca_ta_token.present? && arca_ta_sign.present? && arca_ta_expires_at.present? && arca_ta_expires_at > buffer.from_now
  end

  def live_arca?
    arca_environment.in?(%w[homologacion produccion])
  end

  private

  def assign_default_name
    self.name = store&.name.presence || "Emisor Principal" if name.blank?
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
end
