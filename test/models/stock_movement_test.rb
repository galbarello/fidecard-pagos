require "test_helper"

class StockMovementTest < ActiveSupport::TestCase
  test "record! atomically updates product stock and creates audit ledger" do
    product = products(:yerba)
    initial = product.stock_quantity

    mv = StockMovement.record!(
      product: product,
      delta: 10,
      movement_type: "restock",
      user: users(:foo),
      note: "Ingreso proveedor"
    )

    assert_equal initial + 10, product.reload.stock_quantity
    assert_equal initial + 10, mv.stock_after
    assert_equal "restock", mv.movement_type
    assert_equal stores(:foo_store), mv.store
  end

  test "allows negative stock on sales and deduct_stock_once! is idempotent" do
    product = products(:cafe_bajo_stock) # stock_quantity = 2
    outcome = Orders::CreateAndCharge.new(
      store: stores(:foo_store),
      user: users(:foo),
      params: {
        payment_provider: "cash",
        cash_received: 20000,
        order_items_attributes: [
          { product_id: product.id, quantity: 4 }
        ]
      }
    ).call
    order = outcome.order

    assert_equal 15200.00, order.amount.to_f
    assert outcome.success
    assert_equal "approved", order.reload.status
    assert_equal 4800.00, order.cash_change.to_f
    assert_equal(-2, product.reload.stock_quantity)
    assert_not_nil order.stock_deducted_at

    # Calling deduct_stock_once! again must not double-deduct
    assert_not order.deduct_stock_once!
    assert_equal(-2, product.reload.stock_quantity)
    assert_equal 1, order.stock_movements.count
  end

  test "cash order rejects insufficient cash_received" do
    order = Order.new(
      store: stores(:foo_store),
      payment_provider: "cash",
      amount: 500,
      cash_received: 200
    )
    assert_not order.valid?
    assert order.errors[:cash_received].any?
  end
end
