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

  attr_accessor :card_token, :payer_identification_type, :payer_identification_number

  before_validation :assign_defaults, on: :create
  before_validation :compute_amount_from_items, on: :create
  before_validation :apply_loyalty_calculation, on: :create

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
    return false unless qr_active? || wallet_active? || transfer_active?

    result = Payments::Gateway.for(payment_provider).cancel(self)
    apply_payment_result!(result, action: "cancel")
    result.status == "cancelled"
  end

  def confirm_transfer!(reference: nil)
    return false unless transfer_active?

    result = Payments::TransferGateway.new.confirm(self, reference: reference)
    apply_payment_result!(result, action: "transfer_confirm")
    result.success?
  end

  def apply_payment_result!(result, action: "purchase")
    updates = { status: result.status }
    updates[:external_order_id] = result.external_order_id if result.external_order_id.present?
    updates[:qr_data] = result.qr_data if result.qr_data.present?
    updates[:payment_provider] = result.provider if result.provider.in?(%w[apple_pay google_pay])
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

    if result.status == "approved"
      deduct_stock_once!
      settle_loyalty_once!
    end

    result
  end

  # Atomically redeems/awards loyalty points and increments customer visit count exactly once.
  def settle_loyalty_once!
    with_lock do
      return false if loyalty_settled_at.present?
      return false unless customer.present? && store&.loyalty_enabled?

      if points_redeemed.to_i > 0
        LoyaltyTransaction.record!(
          customer: customer,
          delta: -points_redeemed.to_i,
          transaction_type: "redeem",
          order: self,
          user: user,
          discount_amount: discount_amount.to_d,
          note: "Canje de puntos en orden ##{id}"
        )
      end

      if points_earned.to_i > 0
        LoyaltyTransaction.record!(
          customer: customer,
          delta: points_earned.to_i,
          transaction_type: "earn",
          order: self,
          user: user,
          applied_rules: @loyalty_applied_rules || [],
          note: "Puntos ganados en orden ##{id}"
        )
      end

      customer.with_lock do
        customer.update_columns(
          visits_count: customer.visits_count + 1,
          last_visit_at: Time.current,
          updated_at: Time.current
        )
      end

      update_column(:loyalty_settled_at, Time.current)
      true
    end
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

    build_qr_svg(qr_data)
  end

  def checkout_qr_svg(url)
    return nil if url.blank?

    build_qr_svg(url)
  end

  private

  def build_qr_svg(content)
    RQRCode::QRCode.new(content).as_svg(
      color: "0f172a",
      shape_rendering: "crispEdges",
      module_size: 6,
      standalone: true,
      use_path: true,
      viewbox: true
    )
  end

  def assign_defaults
    self.payment_provider = "mercado_pago_qr" if payment_provider.blank?
    self.status = "pending" if status.blank?
    self.external_reference ||= SecureRandom.uuid
    if express_wallet?
      self.public_token ||= SecureRandom.urlsafe_base64(24)
      self.expires_at ||= 15.minutes.from_now
    end
  end

  def compute_amount_from_items
    return if order_items.empty?

    total = order_items.reject(&:marked_for_destruction?).sum do |item|
      price = item.product&.price || item.unit_price.presence || 0
      (price.to_d * item.quantity.to_i).round(2)
    end
    self.amount = total if total > 0
  end

  def apply_loyalty_calculation
    return unless customer.present? && store&.loyalty_enabled? && amount.to_d > 0

    qty = order_items.any? ? order_items.reject(&:marked_for_destruction?).sum { |item| item.quantity.to_i } : 1
    calc = Loyalty::Calculator.new(
      store: store,
      customer: customer,
      subtotal: amount.to_d,
      quantity: qty,
      payment_provider: payment_provider,
      points_to_redeem: points_redeemed.to_i
    ).call

    self.subtotal_amount = calc.subtotal
    self.discount_amount = calc.total_discount
    self.points_redeemed = calc.points_redeemed
    self.points_earned = calc.points_earned
    self.amount = calc.net_amount
    @loyalty_applied_rules = calc.applied_rules
  end

  def validate_cash_received
    return if cash_received.blank? || amount.blank?

    if cash_received.to_d < amount.to_d
      errors.add(:cash_received, "debe ser mayor o igual al monto total")
    end
  end
end
