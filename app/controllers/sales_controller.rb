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

    summary = Sales::DailySummaryQuery.new(
      store: current_store,
      range: @range,
      provider_labels: PROVIDER_LABELS
    ).call

    @total_revenue      = summary.total_revenue
    @approved_count     = summary.approved_count
    @pending_count      = summary.pending_count
    @items_sold_count   = summary.items_sold_count
    @total_orders_count = summary.total_orders_count
    @breakdown          = summary.breakdown

    @orders, @pagination = paginate(orders_scope)
    @monitor = current_entitlements.allows?(:monotributo_alerts) ? Fiscal::MonotributoMonitor.new(store: current_store).call : nil
  end

  private

  def parse_date(value)
    return Time.zone.today if value.blank?

    Date.iso8601(value.to_s)
  rescue ArgumentError
    Time.zone.today
  end
end
