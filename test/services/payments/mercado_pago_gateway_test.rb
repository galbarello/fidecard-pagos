require "test_helper"

module Payments
  class MercadoPagoGatewayTest < ActiveSupport::TestCase
    FakePaymentResource = Struct.new(:create_handler, :get_handler) do
      def create(payload, request_options: nil)
        create_handler.call(payload, request_options)
      end

      def get(id)
        get_handler.call(id)
      end
    end

    FakeSdk = Struct.new(:payment)

    def build_mp_order(overrides = {})
      Order.create!({
        store: stores(:foo_store),
        payment_provider: "mercado_pago",
        amount: 150.50,
        card_token: "tok_test_123",
        payer_email: "comprador@example.com",
        payment_method_id: "visa",
        finana: 3,
        description: "Compra Test"
      }.merge(overrides))
    end

    test "purchase succeeds on 201 approved and sends X-Idempotency-Key" do
      order = build_mp_order
      captured_payload = nil
      captured_headers = nil

      sdk = FakeSdk.new(
        FakePaymentResource.new(
          ->(payload, opts) {
            captured_payload = payload
            captured_headers = opts.custom_headers
            {
              status: 201,
              response: {
                "id" => 987654321,
                "status" => "approved",
                "status_detail" => "accredited",
                "authorization_code" => "AUTH99",
                "external_reference" => order.external_reference
              }
            }
          },
          nil
        )
      )

      result = Payments::MercadoPagoGateway.new(sdk: sdk).purchase(order)

      assert result.success?
      assert_not result.pending?
      assert_equal "approved", result.status
      assert_equal "accredited", result.status_detail
      assert_equal "987654321", result.external_payment_id
      assert_equal "AUTH99", result.authorization
      assert_equal 150.50, captured_payload[:transaction_amount]
      assert_equal 3, captured_payload[:installments]
      assert_equal order.external_reference, captured_headers["x-idempotency-key"]
    end

    test "purchase maps in_process to pending result" do
      order = build_mp_order
      sdk = FakeSdk.new(
        FakePaymentResource.new(
          ->(_payload, _opts) {
            {
              status: 201,
              response: {
                "id" => 111222,
                "status" => "in_process",
                "status_detail" => "pending_contingency"
              }
            }
          },
          nil
        )
      )

      result = Payments::MercadoPagoGateway.new(sdk: sdk).purchase(order)

      assert_not result.success?
      assert result.pending?
      assert_equal "in_process", result.status
      assert_includes result.message, "procesando"
    end

    test "purchase maps rejected payment with Spanish status message" do
      order = build_mp_order
      sdk = FakeSdk.new(
        FakePaymentResource.new(
          ->(_payload, _opts) {
            {
              status: 201,
              response: {
                "id" => 333444,
                "status" => "rejected",
                "status_detail" => "cc_rejected_insufficient_amount"
              }
            }
          },
          nil
        )
      )

      result = Payments::MercadoPagoGateway.new(sdk: sdk).purchase(order)

      assert_not result.success?
      assert_equal "rejected", result.status
      assert_equal "Fondos insuficientes en la tarjeta.", result.message
    end

    test "purchase rescues SDK exceptions gracefully" do
      order = build_mp_order
      sdk = FakeSdk.new(
        FakePaymentResource.new(->(_p, _o) { raise StandardError, "timeout" }, nil)
      )

      result = Payments::MercadoPagoGateway.new(sdk: sdk).purchase(order)

      assert_not result.success?
      assert_equal "rejected", result.status
      assert_equal "sdk_error", result.status_detail
      assert_includes result.message, "timeout"
    end
  end
end
