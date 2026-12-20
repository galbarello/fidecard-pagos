require "openssl"

module Payments
  # Verifies Mercado Pago HMAC-SHA256 webhook signatures using the official manifest:
  #   id:<data.id>;request-id:<x-request-id>;ts:<ts>;
  class MercadoPagoWebhookVerifier
    def self.sign(data_id:, request_id:, secret:, ts: Time.now.to_i.to_s)
      manifest = build_manifest(data_id: data_id, request_id: request_id, ts: ts)
      v1 = OpenSSL::HMAC.hexdigest("SHA256", secret.to_s, manifest)
      "ts=#{ts},v1=#{v1}"
    end

    def self.valid?(x_signature:, x_request_id:, data_id:, secret:)
      return false if x_signature.blank? || x_request_id.blank? || data_id.blank? || secret.blank?

      parts = parse_signature_header(x_signature)
      ts = parts["ts"]
      v1 = parts["v1"]
      return false if ts.blank? || v1.blank?

      manifest = build_manifest(data_id: data_id, request_id: x_request_id, ts: ts)
      expected = OpenSSL::HMAC.hexdigest("SHA256", secret.to_s, manifest)

      ActiveSupport::SecurityUtils.secure_compare(expected, v1)
    end

    def self.build_manifest(data_id:, request_id:, ts:)
      "id:#{data_id.to_s.downcase};request-id:#{request_id};ts:#{ts};"
    end

    def self.parse_signature_header(header)
      header.to_s.split(",").each_with_object({}) do |part, hash|
        key, value = part.strip.split("=", 2)
        hash[key] = value if key.present? && value.present?
      end
    end
  end
end
