require "test_helper"

module Payments
  class MercadoPagoQrGatewayTest < ActiveSupport::TestCase
    def build_qr_order(overrides = {})
      Order.create!({
        store: stores(:foo_store),
        payment_provider: "mercado_pago_qr",
        amount: 250.75,
        description: "Venta QR"
      }.merge(overrides))
    end

    test "creates dynamic QR order via POST /v1/orders with X-Idempotency-Key" do
      order = build_qr_order
      captured = {}

      http_client = lambda do |method, path, body:, idempotency_key:|
        captured = { method: method, path: path, body: body, idempotency_key: idempotency_key }
        [
          201,
          {
            "id" => "ORD01JTESTQR123",
            "type" => "qr",
            "status" => "created",
            "total_amount" => "250.75",
            "external_reference" => order.external_reference,
            "type_response" => {
              "qr_data" => "00020101021243650016COM.MERCADOPAGO.TEST"
            }
          }
        ]
      end

      result = Payments::MercadoPagoQrGateway.new(http_client: http_client).purchase(order)

      assert_equal :post, captured[:method]
      assert_equal "/v1/orders", captured[:path]
      assert_equal "qr", captured[:body][:type]
      assert_equal "dynamic", captured[:body][:config][:qr][:mode]
      assert_equal "250.75", captured[:body][:total_amount]
      assert_equal order.external_reference, captured[:idempotency_key]

      assert result.pending?
      assert_equal "created", result.status
      assert_equal "ORD01JTESTQR123", result.external_order_id
      assert_equal "00020101021243650016COM.MERCADOPAGO.TEST", result.qr_data
    end

    test "fetch_order maps processed status to approved" do
      http_client = lambda do |method, path, **|
        assert_equal :get, method
        assert_equal "/v1/orders/ORD01PAID", path
        [
          200,
          {
            "id" => "ORD01PAID",
            "status" => "processed",
            "status_detail" => "accredited",
            "transactions" => {
              "payments" => [ { "id" => "PAY-999", "status" => "processed" } ]
            }
          }
        ]
      end

      result = Payments::MercadoPagoQrGateway.new(http_client: http_client).fetch_order("ORD01PAID")

      assert result.success?
      assert_equal "approved", result.status
      assert_equal "PAY-999", result.external_payment_id
    end

    test "cancel sends POST /v1/orders/:id/cancel and returns cancelled" do
      order = build_qr_order(external_order_id: "ORD01CANCEL", status: "created")
      called_path = nil

      http_client = lambda do |method, path, idempotency_key:, **|
        assert_equal :post, method
        assert idempotency_key.present?
        called_path = path
        [ 200, { "id" => "ORD01CANCEL", "status" => "canceled" } ]
      end

      result = Payments::MercadoPagoQrGateway.new(http_client: http_client).cancel(order)

      assert_equal "/v1/orders/ORD01CANCEL/cancel", called_path
      assert_equal "cancelled", result.status
    end
  end
end
