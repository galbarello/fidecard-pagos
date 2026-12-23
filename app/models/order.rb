require "securerandom"

class Order < ApplicationRecord
  include StoreScoped

  PAYMENT_PROVIDERS = %w[cash transfer mercado_pago_qr mercado_pago express_wallet apple_pay google_pay].freeze
  WALLET_PROVIDERS  = %w[express_wallet apple_pay google_pay].freeze
  TERMINAL_STATUSES = %w[approved rejected cancelled expired].freeze
  PENDING_STATUSES  = %w[pending created in_process].freeze

  belongs_to :user, optional: true
  belongs_to :customer, optional: true
  has_many :transactions, class_name: "OrderTransaction", dependent: :destroy
  has_many :order_items, dependent: :destroy
  has_many :stock_movements, dependent: :nullify
  has_many :loyalty_transactions, dependent: :nullify
  has_many :invoices, dependent: :nullify

  accepts_nested_attributes_for :order_items, allow_destroy: true

  attr_accessor :card_token, :payer_identification_type, :payer_identification_number, :loyalty_applied_rules

  before_validation :assign_defaults, on: :create

  validates :payment_provider, inclusion: { in: PAYMENT_PROVIDERS }
  validates :amount, presence: true, numericality: { greater_than: 0 }
  validate :validate_cash_received, if: :cash?

  # Mercado Pago Card Payment Brick validations (PCI-safe token, never raw PAN/CVV)
  validates :card_token, presence: true, on: :create, if: :mercado_pago_card?
  validates :payer_email, presence: true,
                          format: { with: /\A[^@\s]+@[^@\s]+\.[^@\s]+\z/ },
                          if: :mercado_pago_card?

  def cash?
    payment_provider == "cash"
  end

  def transfer?
    payment_provider == "transfer"
  end

  def transfer_active?
    transfer? && status == "created"
  end

  def mercado_pago_card?
    payment_provider == "mercado_pago"
  end

  def mercado_pago_qr?
    payment_provider == "mercado_pago_qr"
  end

  def mercado_pago?
    mercado_pago_card? || mercado_pago_qr?
  end

  def express_wallet?
    payment_provider.in?(WALLET_PROVIDERS)
  end

  def expired?
    expires_at.present? && expires_at < Time.current
  end

  def wallet_active?
    express_wallet? && status == "created" && public_token.present? && !expired?
  end

  def approved?
    status == "approved"
  end

  def rejected?
    status == "rejected"
  end

  def cancelled?
    status == "cancelled" || status == "expired"
  end

  def qr_active?
    mercado_pago_qr? && status == "created" && qr_data.present?
  end

  def pending_payment?
    status.in?(PENDING_STATUSES)
  end

  def terminal?
    status.in?(TERMINAL_STATUSES)
  end

  def authorized_factura
    invoices.authorized.facturas.order(id: :desc).first
  end

  def price_in_cents
    (amount.to_d * 100).round.to_i
  end

  # Thin backward-compatible delegators to Orders::* commands & QrPresenter
  def purchase
    result = Payments::Gateway.for(payment_provider).purchase(self)
    Orders::ApplyPaymentResult.call(self, result: result, action: mercado_pago_qr? ? "qr_create" : "purchase")
    result.success?
  end

  def refresh_status!
    Orders::RefreshStatus.call(self)
  end

  def cancel_qr!
    Orders::Cancel.call(self)
  end

  def confirm_transfer!(reference: nil)
    Orders::ConfirmTransfer.call(self, reference: reference)
  end

  def apply_payment_result!(result, action: "purchase")
    Orders::ApplyPaymentResult.call(self, result: result, action: action)
  end

  def deduct_stock_once!
    Orders::ApplyPaymentResult.new(order: self, result: nil).deduct_stock_once!
  end

  def settle_loyalty_once!
    Orders::ApplyPaymentResult.new(order: self, result: nil).settle_loyalty_once!
  end

  def qr_svg
    QrPresenter.svg(qr_data, module_size: 6)
  end

  def checkout_qr_svg(url)
    QrPresenter.svg(url, module_size: 6)
  end

  private

  def assign_defaults
    self.payment_provider = "mercado_pago_qr" if payment_provider.blank?
    self.status = "pending" if status.blank?
    self.external_reference ||= SecureRandom.uuid
    if express_wallet?
      self.public_token ||= SecureRandom.urlsafe_base64(24)
      self.expires_at ||= 15.minutes.from_now
    end
  end

  def validate_cash_received
    return if cash_received.blank? || amount.blank?

    if cash_received.to_d < amount.to_d
      errors.add(:cash_received, "debe ser mayor o igual al monto total")
    end
  end
end
