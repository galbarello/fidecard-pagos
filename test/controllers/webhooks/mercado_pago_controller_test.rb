require "test_helper"

module Webhooks
  class MercadoPagoControllerTest < ActionDispatch::IntegrationTest
    test "rejects webhook with invalid signature" do
      post webhooks_mercado_pago_url,
           params: { type: "payment", data: { id: "999" } },
           as: :json,
           headers: { "X-Signature" => "ts=1,v1=invalid", "X-Request-Id" => "req-1" }

      assert_response :unauthorized
    end

    test "reconciles QR order webhook and updates order status idempotently" do
      order = Order.create!(
        store: stores(:foo_store),
        payment_provider: "mercado_pago_qr",
        amount: 300.00,
        status: "created",
        external_order_id: "ORD-WH-100",
        qr_data: "000201MOCK"
      )

      sig = Payments::MercadoPagoWebhookVerifier.sign(
        data_id: "ORD-WH-100",
        request_id: "req-qr-1",
        secret: MercadoPagoConfig.webhook_secret
      )

      assert_enqueued_with(job: Payments::ReconcileWebhookJob) do
        post webhooks_mercado_pago_url,
             params: {
               type: "order",
               data: { id: "ORD-WH-100", status: "processed", external_reference: order.external_reference }
             },
             as: :json,
             headers: { "X-Signature" => sig, "X-Request-Id" => "req-qr-1" }
      end
      assert_response :ok

      assert_difference("order.transactions.count", 1) do
        perform_enqueued_jobs
      end
      assert_equal "approved", order.reload.status

      # Re-sending identical webhook should be idempotent (no duplicate transaction)
      assert_no_difference("order.transactions.count") do
        perform_enqueued_jobs do
          post webhooks_mercado_pago_url,
               params: {
                 type: "order",
                 data: { id: "ORD-WH-100", status: "processed", external_reference: order.external_reference }
               },
               as: :json,
               headers: { "X-Signature" => sig, "X-Request-Id" => "req-qr-1" }
        end
      end
      assert_response :ok
    end

    test "reconciles Card payment webhook from in_process to approved" do
      order = Order.create!(
        store: stores(:foo_store),
        payment_provider: "mercado_pago",
        amount: 120.50,
        card_token: "MOCK_PENDING",
        payer_email: "buyer@example.com"
      )
      order.purchase
      assert_equal "in_process", order.reload.status

      payment_id = order.transactions.last.external_payment_id
      sig = Payments::MercadoPagoWebhookVerifier.sign(
        data_id: payment_id,
        request_id: "req-pay-1",
        secret: MercadoPagoConfig.webhook_secret
      )

      perform_enqueued_jobs do
        post webhooks_mercado_pago_url,
             params: {
               type: "payment",
               data: { id: payment_id, status: "approved", external_reference: order.external_reference }
             },
             as: :json,
             headers: { "X-Signature" => sig, "X-Request-Id" => "req-pay-1" }
      end

      assert_response :ok
      assert_equal "approved", order.reload.status
    end
  end
end
