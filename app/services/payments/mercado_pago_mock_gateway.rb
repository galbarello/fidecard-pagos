require "securerandom"

module Payments
  # Offline mocking infrastructure for Mercado Pago (Card Brick & Dynamic QR).
  # Eliminates external network calls and fees during development, demos, and CI.
  class MercadoPagoMockGateway
    CARD_TOKEN_OUTCOMES = {
      "MOCK_PENDING" => {
        status: "in_process",
        success: false,
        pending: true,
        status_detail: "pending_contingency",
        message: "[MOCK] Pago en proceso de revisión."
      },
      "MOCK_REJECTED" => {
        status: "rejected",
        success: false,
        pending: false,
        status_detail: "cc_rejected_insufficient_amount",
        message: "[MOCK] Fondos insuficientes en la tarjeta."
      },
      "MOCK_BAD_CVV" => {
        status: "rejected",
        success: false,
        pending: false,
        status_detail: "cc_rejected_bad_filled_security_code",
        message: "[MOCK] Código de seguridad (CVV) incorrecto."
      }
    }.freeze

    def purchase(order)
      if order.mercado_pago_qr?
        create_mock_qr(order)
      else
        create_mock_card_payment(order)
      end
    end

    def fetch_status(order)
      Result.new(
        provider: order.payment_provider,
        success: order.approved?,
        pending: order.pending_payment?,
        status: order.status,
        status_detail: order.transactions.last&.status_detail || order.status,
        external_order_id: order.external_order_id,
        external_payment_id: order.transactions.last&.external_payment_id,
        qr_data: order.qr_data,
        authorization: order.transactions.last&.authorization,
        message: order.transactions.last&.message || "[MOCK] Estado actual: #{order.status}",
        params: { "mock" => true, "status" => order.status }
      )
    end

    def cancel(order)
      Result.new(
        provider: order.payment_provider,
        success: false,
        pending: false,
        status: "cancelled",
        status_detail: "cancelled_by_merchant",
        external_order_id: order.external_order_id,
        message: "[MOCK] Orden QR cancelada localmente.",
        params: { "mock" => true, "id" => order.external_order_id, "status" => "cancelled" }
      )
    end

    def simulate(order, outcome:)
      payment_id = "MP-MOCK-#{SecureRandom.hex(4).upcase}"

      case outcome.to_s
      when "approved"
        Result.new(
          provider: order.payment_provider,
          success: true,
          pending: false,
          status: "approved",
          status_detail: "accredited",
          external_order_id: order.external_order_id,
          external_payment_id: payment_id,
          authorization: "AUTH-#{SecureRandom.hex(3).upcase}",
          message: "[MOCK] Pago simulado y acreditado correctamente.",
          params: {
            "mock" => true,
            "payment_id" => payment_id,
            "wallet" => order.mercado_pago_qr? ? "QR Interoperable (Mercado Pago / MODO)" : "Tarjeta MP",
            "amount" => format("%.2f", order.amount.to_d),
            "external_reference" => order.external_reference
          }
        )
      when "in_process", "pending"
        Result.new(
          provider: order.payment_provider,
          success: false,
          pending: true,
          status: "in_process",
          status_detail: "pending_contingency",
          external_order_id: order.external_order_id,
          external_payment_id: payment_id,
          message: "[MOCK] Pago simulado en estado pendiente.",
          params: { "mock" => true, "payment_id" => payment_id, "status" => "in_process" }
        )
      else
        Result.new(
          provider: order.payment_provider,
          success: false,
          pending: false,
          status: "rejected",
          status_detail: "cc_rejected_insufficient_amount",
          external_order_id: order.external_order_id,
          external_payment_id: payment_id,
          message: "[MOCK] Pago simulado como rechazado.",
          params: { "mock" => true, "payment_id" => payment_id, "status" => "rejected" }
        )
      end
    end

    private

    def create_mock_qr(order)
      ext_order_id = "ORD-MOCK-#{SecureRandom.hex(5).upcase}"
      amount_str = format("%.2f", order.amount.to_d)
      # Realistic EMVCo-formatted payload (interoperable QR format) for offline SVG rendering
      qr_payload = "00020101021243650016COM.MERCADOPAGO.MOCK0210#{ext_order_id}52045499530303254#{format('%02d', amount_str.length)}#{amount_str}5802AR5914FIDECARD PAGOS6012BUENOS AIRES6304MOCK"

      Result.new(
        provider: "mercado_pago_qr",
        success: false,
        pending: true,
        status: "created",
        status_detail: "waiting_for_scan",
        external_order_id: ext_order_id,
        qr_data: qr_payload,
        message: "[MOCK] QR dinámico generado sin conexión a Mercado Pago.",
        params: {
          "mock" => true,
          "id" => ext_order_id,
          "type" => "qr",
          "mode" => "dynamic",
          "total_amount" => amount_str,
          "external_reference" => order.external_reference
        }
      )
    end

    def create_mock_card_payment(order)
      payment_id = "MP-MOCK-#{SecureRandom.hex(4).upcase}"
      preset = CARD_TOKEN_OUTCOMES[order.card_token.to_s.upcase] || {
        status: "approved",
        success: true,
        pending: false,
        status_detail: "accredited",
        message: "[MOCK] Pago con tarjeta acreditado correctamente."
      }

      Result.new(
        provider: "mercado_pago",
        success: preset[:success],
        pending: preset[:pending],
        status: preset[:status],
        status_detail: preset[:status_detail],
        external_payment_id: payment_id,
        authorization: preset[:success] ? "AUTH-#{SecureRandom.hex(3).upcase}" : nil,
        message: preset[:message],
        params: {
          "mock" => true,
          "id" => payment_id,
          "status" => preset[:status],
          "status_detail" => preset[:status_detail],
          "payment_method_id" => order.payment_method_id.presence || "visa",
          "installments" => [ (order.finana || 1).to_i, 1 ].max,
          "transaction_amount" => order.amount.to_f.round(2),
          "payer_email" => order.payer_email,
          "external_reference" => order.external_reference
        }
      )
    end
  end
end
