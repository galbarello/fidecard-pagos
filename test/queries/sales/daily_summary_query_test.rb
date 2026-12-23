require "test_helper"

module Sales
  class DailySummaryQueryTest < ActiveSupport::TestCase
    setup do
      @store = stores(:foo_store)
      @user = users(:foo)
      @yerba = products(:yerba)
      Order.unscoped.where(store: @store).destroy_all
    end

    test "computes revenue, status counts, items sold, and provider breakdown in SQL" do
      today = Time.zone.today
      range = today.beginning_of_day..today.end_of_day

      cash_order = @store.orders.create!(
        user: @user, payment_provider: "cash", amount: 5000.00,
        cash_received: 5000.00, cash_change: 0, status: "approved"
      )
      cash_order.order_items.create!(
        product: @yerba, product_name: @yerba.name, unit_price: 2500.00, quantity: 2, subtotal: 5000.00
      )

      @store.orders.create!(
        user: @user, payment_provider: "transfer", amount: 1500.50, status: "approved"
      )
      @store.orders.create!(
        user: @user, payment_provider: "mercado_pago_qr", amount: 900.00, status: "created"
      )
      # Out-of-range and other-store orders must be excluded
      @store.orders.create!(
        user: @user, payment_provider: "cash", amount: 8000.00, cash_received: 8000.00,
        status: "approved", created_at: 2.days.ago
      )
      stores(:bar_store).orders.create!(
        user: users(:bar), payment_provider: "cash", amount: 9999.00, cash_received: 9999.00,
        status: "approved"
      )

      result = Sales::DailySummaryQuery.new(
        store: @store,
        range: range,
        provider_labels: SalesController::PROVIDER_LABELS
      ).call

      assert_equal 6500.50.to_d, result.total_revenue
      assert_equal 2, result.approved_count
      assert_equal 1, result.pending_count
      assert_equal 3, result.total_orders_count
      assert_equal 2, result.items_sold_count

      cash_row = result.breakdown.find { |r| r[:provider] == "cash" }
      transfer_row = result.breakdown.find { |r| r[:provider] == "transfer" }
      assert_equal 1, cash_row[:count]
      assert_equal 5000.00.to_d, cash_row[:total]
      assert_equal 1, transfer_row[:count]
      assert_equal 1500.50.to_d, transfer_row[:total]
    end
  end
end
