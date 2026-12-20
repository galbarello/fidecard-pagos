require "securerandom"

class Order < ApplicationRecord
  include StoreScoped

  PAYMENT_PROVIDERS = %w[cash mercado_pago_qr mercado_pago paypal].freeze
  TERMINAL_STATUSES = %w[approved rejected cancelled expired].freeze
  PENDING_STATUSES  = %w[pending created in_process].freeze

  belongs_to :user, optional: true
  has_many :transactions, class_name: "OrderTransaction", dependent: :destroy
  has_many :order_items, dependent: :destroy
  has_many :stock_movements, dependent: :nullify

  accepts_nested_attributes_for :order_items, allow_destroy: true

  attr_accessor :card_number, :card_verification, :card_token,
                :payer_identification_type, :payer_identification_number

  before_validation :assign_defaults, on: :create
  before_validation :compute_amount_from_items, on: :create

  validates :payment_provider, inclusion: { in: PAYMENT_PROVIDERS }
  validates :amount, presence: true, numericality: { greater_than: 0 }
  validate :validate_cash_received, if: :cash?

  # Legacy ActiveMerchant / PayPal validations
  validates :card_number, presence: true, if: :paypal?
  validates :card_verification, presence: true, length: { in: 3..4 }, if: :paypal?

  # Mercado Pago Card Payment Brick validations (PCI-safe token, never raw PAN/CVV)
  validates :card_token, presence: true, on: :create, if: :mercado_pago_card?
  validates :payer_email, presence: true,
                          format: { with: /\A[^@\s]+@[^@\s]+\.[^@\s]+\z/ },
                          if: :mercado_pago_card?

  def cash?
    payment_provider == "cash"
  end

  def paypal?
    payment_provider == "paypal"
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

  def purchase
    result = Payments::Gateway.for(payment_provider).purchase(self)
    apply_payment_result!(result, action: mercado_pago_qr? ? "qr_create" : "purchase")
    result.success?
  end

  def refresh_status!
    return self if terminal? || !mercado_pago?

    result = Payments::Gateway.for(payment_provider).fetch_status(self)
    apply_payment_result!(result, action: "status_check") if result
    self
  end

  def cancel_qr!
    return false unless qr_active?

    result = Payments::Gateway.for(payment_provider).cancel(self)
    apply_payment_result!(result, action: "cancel")
    result.status == "cancelled"
  end

  def apply_payment_result!(result, action: "purchase")
    updates = { status: result.status }
    updates[:external_order_id] = result.external_order_id if result.external_order_id.present?
    updates[:qr_data] = result.qr_data if result.qr_data.present?
    update_columns(updates.merge(updated_at: Time.current))

    # Avoid recording duplicate transactions for idempotent webhook/polling deliveries
    already_recorded =
      (result.external_payment_id.present? &&
       transactions.exists?(external_payment_id: result.external_payment_id, status: result.status)) ||
      (action == "status_check" && transactions.last&.status == result.status)

    unless already_recorded
      transactions.create!(
        action: action,
        amount: price_in_cents,
        provider: result.provider,
        external_payment_id: result.external_payment_id,
        status: result.status,
        status_detail: result.status_detail,
        success: result.success?,
        authorization: result.authorization,
        message: result.message,
        params: result.params
      )
    end

    deduct_stock_once! if result.status == "approved"

    result
  end

  # Atomically deducts stock for all line items exactly once when an order becomes approved.
  # Safe against duplicate webhooks or status polling.
  def deduct_stock_once!
    with_lock do
      return false if stock_deducted_at.present?
      return false if order_items.empty?

      order_items.includes(:product).each do |item|
        next unless item.product.present?

        StockMovement.record!(
          product: item.product,
          delta: -item.quantity,
          movement_type: "sale",
          order: self,
          user: user,
          note: "Venta orden ##{id}"
        )
      end

      update_column(:stock_deducted_at, Time.current)
      true
    end
  end

  def price_in_cents
    (amount.to_d * 100).round.to_i
  end

  def qr_svg
    return nil if qr_data.blank?

    RQRCode::QRCode.new(qr_data).as_svg(
      color: "0f172a",
      shape_rendering: "crispEdges",
      module_size: 6,
      standalone: true,
      use_path: true,
      viewbox: true
    )
  end

  def purchase_options
    {
      ip: ip_address,
      billing_address: {
        name: [ first_name, last_name ].compact.join(" ").presence || "Ryan Bates",
        address1: "123 Main St.",
        city: "New York",
        state: "NY",
        country: "US",
        zip: "10001"
      }
    }
  end

  def credit_card
    @credit_card ||= ActiveMerchant::Billing::CreditCard.new(
      brand: card_type,
      number: card_number,
      verification_value: card_verification,
      month: card_expires_on&.month,
      year: card_expires_on&.year,
      first_name: first_name,
      last_name: last_name
    )
  end

  private

  def assign_defaults
    self.payment_provider = "paypal" if payment_provider.blank?
    self.status = "pending" if status.blank?
    self.external_reference ||= SecureRandom.uuid
  end

  def compute_amount_from_items
    return if order_items.empty?

    total = order_items.reject(&:marked_for_destruction?).sum do |item|
      price = item.product&.price || item.unit_price.presence || 0
      (price.to_d * item.quantity.to_i).round(2)
    end
    self.amount = total if total > 0
  end

  def validate_cash_received
    return if cash_received.blank? || amount.blank?

    if cash_received.to_d < amount.to_d
      errors.add(:cash_received, "debe ser mayor o igual al monto total")
    end
  end
end
