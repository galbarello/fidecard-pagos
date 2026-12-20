class SalesController < ApplicationController
  before_action :login_required

  PROVIDER_LABELS = {
    "cash" => "Efectivo",
    "transfer" => "Transferencia",
    "mercado_pago_qr" => "QR Interoperable",
    "mercado_pago" => "Tarjeta MP",
    "apple_pay" => "Apple Pay",
    "google_pay" => "Google Pay",
    "express_wallet" => "Apple / Google Pay"
  }.freeze

  def index
    @date = parse_date(params[:date])
    @range = @date.beginning_of_day..@date.end_of_day

    orders_scope = current_store.orders
                                .where(created_at: @range)
                                .includes(:order_items, :user, :customer, :invoices)
                                .order(created_at: :desc)

    all_day_orders = orders_scope.to_a
    @approved_orders = all_day_orders.select(&:approved?)
    @total_revenue = @approved_orders.sum { |order| order.amount.to_d }
    @approved_count = @approved_orders.size
    @pending_count = all_day_orders.count(&:pending_payment?)
    @items_sold_count = @approved_orders.sum { |order| order.order_items.sum(&:quantity) }
    @total_orders_count = all_day_orders.size

    @orders, @pagination = paginate(orders_scope)
    @monitor = Fiscal::MonotributoMonitor.new(store: current_store).call

    @breakdown = PROVIDER_LABELS.map do |provider, label|
      matching = @approved_orders.select { |order| order.payment_provider == provider }
      {
        provider: provider,
        label: label,
        count: matching.size,
        total: matching.sum { |order| order.amount.to_d }
      }
    end
  end

  private

  def parse_date(value)
    return Time.zone.today if value.blank?

    Date.iso8601(value.to_s)
  rescue ArgumentError
    Time.zone.today
  end
end
