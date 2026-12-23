require "base64"
require "json"
require "securerandom"

class Invoice < ApplicationRecord
  include StoreScoped

  INVOICE_TYPES = {
    "factura_c" => 11,
    "nota_credito_c" => 13,
    "factura_b" => 6,
    "factura_a" => 1
  }.freeze

  DOC_TYPES = {
    99 => "Consumidor Final",
    96 => "DNI",
    80 => "CUIT"
  }.freeze

  STATUSES = %w[pending authorized rejected].freeze

  belongs_to :fiscal_issuer, optional: true
  belongs_to :order, optional: true
  belongs_to :customer, optional: true
  belongs_to :associated_invoice, class_name: "Invoice", optional: true
  has_many :credit_notes, class_name: "Invoice", foreign_key: :associated_invoice_id, dependent: :nullify

  serialize :raw_response, coder: JSON

  before_validation :assign_defaults, on: :create
  after_commit :invalidate_rolling_12m_cache

  validates :invoice_type, inclusion: { in: INVOICE_TYPES.keys }
  validates :cbte_tipo, presence: true, numericality: { only_integer: true }
  validates :punto_de_venta, presence: true, numericality: { only_integer: true, greater_than: 0 }
  validates :cbte_nro, presence: true, numericality: { only_integer: true, greater_than: 0 },
                       uniqueness: { scope: [ :store_id, :punto_de_venta, :cbte_tipo ] }
  validates :total_amount, presence: true, numericality: { greater_than: 0 }
  validates :status, inclusion: { in: STATUSES }
  validates :public_token, presence: true, uniqueness: true

  scope :authorized, -> { where(status: "authorized") }
  scope :facturas, -> { where(invoice_type: %w[factura_c factura_b factura_a]) }
  scope :credit_notes, -> { where(invoice_type: "nota_credito_c") }
  scope :recent, -> { order(emitted_at: :desc, id: :desc) }

  def authorized?
    status == "authorized"
  end

  def credit_note?
    invoice_type == "nota_credito_c"
  end

  def authorized_credit_note
    credit_notes.authorized.first
  end

  def can_emit_credit_note?
    authorized? && !credit_note? && authorized_credit_note.nil?
  end

  def letter
    case invoice_type
    when "factura_a" then "A"
    when "factura_b" then "B"
    else "C"
    end
  end

  def display_title
    case invoice_type
    when "factura_c" then "Factura C"
    when "nota_credito_c" then "Nota de Crédito C"
    when "factura_b" then "Factura B"
    when "factura_a" then "Factura A"
    else invoice_type.humanize
    end
  end

  def formatted_number
    format("%04d-%08d", punto_de_venta.to_i, cbte_nro.to_i)
  end

  def doc_type_label
    DOC_TYPES[customer_doc_type] || "Consumidor Final"
  end

  # Official ARCA (ex-AFIP) Data QR URL format (RG 4892/2020)
  def arca_qr_url
    return nil unless authorized? && cae.present?

    payload = {
      ver: 1,
      fecha: (emitted_at || created_at || Time.current).strftime("%Y-%m-%d"),
      cuit: (fiscal_issuer&.cuit || store.cuit).to_i,
      ptoVta: punto_de_venta.to_i,
      tipoCmp: cbte_tipo.to_i,
      nroCmp: cbte_nro.to_i,
      importe: total_amount.to_f.round(2),
      moneda: currency == "ARS" ? "PES" : currency,
      ctz: 1,
      tipoDocRec: customer_doc_type.to_i,
      nroDocRec: customer_doc_number.to_s.gsub(/\D/, "").to_i,
      tipoCodAut: "E",
      codAut: cae.to_i
    }
    encoded = Base64.strict_encode64(JSON.generate(payload))
    "https://www.afip.gob.ar/fe/qr/?p=#{encoded}"
  end

  def arca_qr_svg
    QrPresenter.svg(arca_qr_url, module_size: 4)
  end

  private

  def assign_defaults
    self.cbte_tipo ||= INVOICE_TYPES[invoice_type] || 11
    self.public_token ||= SecureRandom.urlsafe_base64(20)
    self.customer_doc_type = 99 if customer_doc_type.blank?
    self.customer_name = "Consumidor Final" if customer_name.blank?
  end

  def invalidate_rolling_12m_cache
    return unless store_id.present?

    Fiscal::Rolling12mRevenueQuery.invalidate!(store_id: store_id, issuer_id: fiscal_issuer_id)
  end
end
