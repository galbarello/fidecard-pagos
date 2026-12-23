module Orders
  # Domain command for creating a store Order from cart items or quick-charge amount,
  # explicitly computing item subtotals and Loyalty::Calculator discounts/points,
  # persisting the Order, and executing the selected payment gateway.
  class CreateAndCharge
    Result = Struct.new(:order, :saved, :success, keyword_init: true)

    def initialize(store:, user:, params:, ip_address: nil)
      @store = store
      @user = user
      @params = params
      @ip_address = ip_address
    end

    def call
      order = @store.orders.new(@params)
      order.user = @user
      order.ip_address = @ip_address

      compute_amount_from_items(order)
      apply_loyalty_calculation(order)

      unless order.save
        return Result.new(order: order, saved: false, success: false)
      end

      gateway_result = Payments::Gateway.for(order.payment_provider).purchase(order)
      ApplyPaymentResult.call(
        order,
        result: gateway_result,
        action: order.mercado_pago_qr? ? "qr_create" : "purchase",
        loyalty_applied_rules: order.loyalty_applied_rules
      )

      Result.new(order: order, saved: true, success: gateway_result.success?)
    end

    private

    def compute_amount_from_items(order)
      return if order.order_items.empty?

      total = order.order_items.reject(&:marked_for_destruction?).sum do |item|
        price = item.product&.price || item.unit_price.presence || 0
        (price.to_d * item.quantity.to_i).round(2)
      end
      order.amount = total if total > 0
    end

    def apply_loyalty_calculation(order)
      return unless order.customer.present? && @store&.loyalty_enabled? && order.amount.to_d > 0

      qty = order.order_items.any? ? order.order_items.reject(&:marked_for_destruction?).sum { |item| item.quantity.to_i } : 1
      calc = Loyalty::Calculator.new(
        store: @store,
        customer: order.customer,
        subtotal: order.amount.to_d,
        quantity: qty,
        payment_provider: order.payment_provider,
        points_to_redeem: order.points_redeemed.to_i
      ).call

      order.subtotal_amount = calc.subtotal
      order.discount_amount = calc.total_discount
      order.points_redeemed = calc.points_redeemed
      order.points_earned = calc.points_earned
      order.amount = calc.net_amount
      order.loyalty_applied_rules = calc.applied_rules
    end
  end
end
