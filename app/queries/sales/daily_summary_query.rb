module Sales
  # CQRS-lite read query computing daily POS KPIs and payment-method breakdowns
  # directly in SQL without instantiating all daily Order/OrderItem records in Ruby.
  class DailySummaryQuery
    Result = Struct.new(
      :total_revenue,
      :approved_count,
      :pending_count,
      :items_sold_count,
      :total_orders_count,
      :breakdown,
      keyword_init: true
    )

    def initialize(store:, range:, provider_labels:)
      @store = store
      @range = range
      @provider_labels = provider_labels
    end

    def call
      base_scope = @store.orders.where(created_at: @range)

      status_counts = base_scope.group(:status).count
      total_orders_count = status_counts.values.sum
      approved_count = status_counts.fetch("approved", 0)
      pending_count = Order::PENDING_STATUSES.sum { |status| status_counts.fetch(status, 0) }

      provider_rows = base_scope
                      .where(status: "approved")
                      .group(:payment_provider)
                      .pluck(:payment_provider, Arel.sql("COUNT(*)"), Arel.sql("COALESCE(SUM(amount), 0)"))

      stats_by_provider = provider_rows.each_with_object({}) do |(provider, count, total), acc|
        acc[provider] = { count: count.to_i, total: total.to_d }
      end

      total_revenue = stats_by_provider.values.sum { |row| row[:total] }

      items_sold_count = OrderItem
                         .joins(:order)
                         .where(orders: { store_id: @store.id, created_at: @range, status: "approved" })
                         .sum(:quantity)

      breakdown = @provider_labels.map do |provider, label|
        stat = stats_by_provider[provider] || { count: 0, total: 0.to_d }
        {
          provider: provider,
          label: label,
          count: stat[:count],
          total: stat[:total]
        }
      end

      Result.new(
        total_revenue: total_revenue,
        approved_count: approved_count,
        pending_count: pending_count,
        items_sold_count: items_sold_count.to_i,
        total_orders_count: total_orders_count,
        breakdown: breakdown
      )
    end
  end
end
