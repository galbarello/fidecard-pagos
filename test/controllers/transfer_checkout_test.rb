require "test_helper"

class TransferCheckoutTest < ActionDispatch::IntegrationTest
  setup do
    @foo_user = users(:foo)
    @bar_user = users(:bar)
    @yerba = products(:yerba)
  end

  test "owner configures store Alias/CVU, creates transfer order, confirms receipt, and deducts stock once" do
    sign_in_as(@foo_user)

    # 1. Save store Alias & CVU in Profile
    patch user_url(@foo_user), params: {
      user: { nombre: @foo_user.nombre },
      store: {
        transfer_alias: "kiosco.foo.mp",
        transfer_cvu: "0000003100012345678901",
        transfer_holder_name: "Kiosco Foo SRL"
      }
    }
    assert_redirected_to root_url
    assert_equal "kiosco.foo.mp", stores(:foo_store).reload.transfer_alias

    # 2. Create transfer order with 2x yerba from Caja
    initial_stock = @yerba.stock_quantity
    post orders_url, params: {
      order: {
        payment_provider: "transfer",
        order_items_attributes: {
          "0" => { product_id: @yerba.id, quantity: 2 }
        }
      }
    }

    order = Order.last
    assert_redirected_to order_url(order)
    assert order.transfer_active?
    # Stock is NOT deducted while awaiting transfer
    assert_equal initial_stock, @yerba.reload.stock_quantity

    follow_redirect!
    assert_response :success
    assert_includes response.body, "kiosco.foo.mp"
    assert_includes response.body, "0000003100012345678901"
    assert_includes response.body, "https://wa.me/?text="

    # 3. Confirm transfer receipt with reference -> approved + stock deducted once
    post confirm_transfer_order_url(order), params: { reference: "COMP-7788" }
    assert_redirected_to order_url(order)
    assert_equal "approved", order.reload.status
    assert_equal initial_stock - 2, @yerba.reload.stock_quantity
    assert_equal "COMP-7788", order.transactions.last.authorization

    follow_redirect!
    assert_response :success
    assert_includes response.body, "Transaccion Aprobada"

    # 4. Duplicate confirm does not double-deduct stock
    post confirm_transfer_order_url(order), params: { reference: "DUP" }
    assert_redirected_to order_url(order)
    assert_equal initial_stock - 2, @yerba.reload.stock_quantity

    # 5. Daily register records Transferencia breakdown
    get sales_url
    assert_response :success
    assert_includes response.body, "Transferencia"
    assert_includes response.body, format("$%.2f", (@yerba.price * 2).round(2))
  end

  test "Store B cannot confirm Store A transfer order" do
    order = Order.create!(
      store: stores(:foo_store),
      user: @foo_user,
      payment_provider: "transfer",
      amount: 500.00,
      status: "created"
    )

    sign_in_as(@bar_user)
    post confirm_transfer_order_url(order), params: { reference: "HACK" }
    assert_response :not_found
    assert_equal "created", order.reload.status
  end
end
