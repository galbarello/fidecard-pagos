module Orders
  # Applies a Payments::Result to an Order idempotently:
  # updates order status/external refs, records OrderTransaction once,
  # and atomically deducts stock and settles loyalty points on approval.
  class ApplyPaymentResult
    def self.call(order, result:, action: "purchase", loyalty_applied_rules: nil)
      new(order: order, result: result, action: action, loyalty_applied_rules: loyalty_applied_rules).call
    end

    def initialize(order:, result:, action: "purchase", loyalty_applied_rules: nil)
      @order = order
      @result = result
      @action = action
      @loyalty_applied_rules = loyalty_applied_rules
    end

    def call
      previous_status = @order.status
      updates = { status: @result.status }
      updates[:external_order_id] = @result.external_order_id if @result.external_order_id.present?
      updates[:qr_data] = @result.qr_data if @result.qr_data.present?
      updates[:payment_provider] = @result.provider if @result.provider.in?(%w[apple_pay google_pay])
      @order.update_columns(updates.merge(updated_at: Time.current))

      record_transaction_once!

      if @result.status == "approved"
        if previous_status != "approved"
          provider_tag = @order.payment_provider.presence || "unknown"
          Yabeda.fidecard_orders_approved_total.increment({ payment_provider: provider_tag })
          Yabeda.fidecard_orders_approved_ars_total.increment({ payment_provider: provider_tag }, by: @order.amount.to_f)
        end
        deduct_stock_once!
        settle_loyalty_once!
        enqueue_auto_invoice!
      end

      broadcast_status_update! if @result.status != previous_status

      @result
    end

    def deduct_stock_once!
      @order.with_lock do
        return false if @order.stock_deducted_at.present?
        return false if @order.order_items.empty?

        @order.order_items.includes(:product).each do |item|
          next unless item.product.present?

          StockMovement.record!(
            product: item.product,
            delta: -item.quantity,
            movement_type: "sale",
            order: @order,
            user: @order.user,
            note: "Venta orden ##{@order.id}"
          )
        end

        @order.update_column(:stock_deducted_at, Time.current)
        true
      end
    end

    def settle_loyalty_once!
      @order.with_lock do
        return false if @order.loyalty_settled_at.present?
        return false unless @order.customer.present? && @order.store&.loyalty_enabled?

        if @order.points_redeemed.to_i > 0
          LoyaltyTransaction.record!(
            customer: @order.customer,
            delta: -@order.points_redeemed.to_i,
            transaction_type: "redeem",
            order: @order,
            user: @order.user,
            discount_amount: @order.discount_amount.to_d,
            note: "Canje de puntos en orden ##{@order.id}"
          )
        end

        if @order.points_earned.to_i > 0
          LoyaltyTransaction.record!(
            customer: @order.customer,
            delta: @order.points_earned.to_i,
            transaction_type: "earn",
            order: @order,
            user: @order.user,
            applied_rules: @loyalty_applied_rules || @order.loyalty_applied_rules || [],
            note: "Puntos ganados en orden ##{@order.id}"
          )
        end

        @order.customer.with_lock do
          @order.customer.update_columns(
            visits_count: @order.customer.visits_count + 1,
            last_visit_at: Time.current,
            updated_at: Time.current
          )
        end

        @order.update_column(:loyalty_settled_at, Time.current)
        true
      end
    end

    private

    def broadcast_status_update!
      return unless defined?(Turbo::StreamsChannel)

      Turbo::StreamsChannel.broadcast_replace_to(
        @order,
        target: "order_status_signal_#{@order.id}",
        html: %(<div id="order_status_signal_#{@order.id}" data-order-status-target="signal" data-status="#{ERB::Util.html_escape(@order.status)}" class="hidden"></div>)
      )
    rescue StandardError => e
      Rails.logger.warn("[SolidCable] Failed broadcasting order ##{@order.id}: #{e.message}")
    end

    def record_transaction_once!
      already_recorded =
        (@result.external_payment_id.present? &&
         @order.transactions.exists?(external_payment_id: @result.external_payment_id, status: @result.status)) ||
        (@action == "status_check" && @order.transactions.last&.status == @result.status)

      return if already_recorded

      @order.transactions.create!(
        action: @action,
        amount: @order.price_in_cents,
        provider: @result.provider,
        external_payment_id: @result.external_payment_id,
        status: @result.status,
        status_detail: @result.status_detail,
        success: @result.success?,
        authorization: @result.authorization,
        message: @result.message,
        params: @result.params
      )
    end

    def enqueue_auto_invoice!
      store = @order.store
      return unless store&.auto_invoice_on_approval? && store.fiscal_configured?
      return if @order.authorized_factura.present?

      Fiscal::AutoAuthorizeInvoiceJob.perform_later(@order.id)
    end
  end
end
