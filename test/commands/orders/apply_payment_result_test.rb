require "test_helper"

module Orders
  class ApplyPaymentResultTest < ActiveSupport::TestCase
    test "broadcasts Turbo Stream signal when order transitions to approved" do
      order = Order.create!(
        store: stores(:foo_store),
        payment_provider: "mercado_pago_qr",
        amount: 450.00,
        status: "created",
        external_order_id: "ORD-STREAM-1",
        qr_data: "000201MOCK"
      )

      result = Payments::Result.new(
        provider: "mercado_pago_qr",
        success: true,
        pending: false,
        status: "approved",
        external_payment_id: "MP-STREAM-1",
        authorization: "AUTH-1",
        message: "Approved"
      )

      Turbo::StreamsChannel.expects(:broadcast_replace_to).with(
        order,
        has_entries(target: "order_status_signal_#{order.id}")
      )

      Orders::ApplyPaymentResult.call(order, result: result, action: "webhook_order")
      assert_equal "approved", order.reload.status
    end
  end
end
