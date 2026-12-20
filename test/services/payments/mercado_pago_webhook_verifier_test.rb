require "test_helper"

module Payments
  class MercadoPagoWebhookVerifierTest < ActiveSupport::TestCase
    test "validates matching HMAC-SHA256 signature" do
      secret = "super_secret_key"
      sig = Payments::MercadoPagoWebhookVerifier.sign(
        data_id: "123456",
        request_id: "req-abc",
        secret: secret,
        ts: "1704908010"
      )

      assert Payments::MercadoPagoWebhookVerifier.valid?(
        x_signature: sig,
        x_request_id: "req-abc",
        data_id: "123456",
        secret: secret
      )
    end

    test "rejects tampered data_id, wrong secret, or missing headers" do
      secret = "super_secret_key"
      sig = Payments::MercadoPagoWebhookVerifier.sign(
        data_id: "123456",
        request_id: "req-abc",
        secret: secret,
        ts: "1704908010"
      )

      assert_not Payments::MercadoPagoWebhookVerifier.valid?(
        x_signature: sig,
        x_request_id: "req-abc",
        data_id: "999999",
        secret: secret
      )
      assert_not Payments::MercadoPagoWebhookVerifier.valid?(
        x_signature: sig,
        x_request_id: "req-abc",
        data_id: "123456",
        secret: "wrong_secret"
      )
      assert_not Payments::MercadoPagoWebhookVerifier.valid?(
        x_signature: nil,
        x_request_id: "req-abc",
        data_id: "123456",
        secret: secret
      )
    end
  end
end
