module Payments
  class ExpressWalletGateway
    ALLOWED_WALLETS = %w[apple_pay google_pay].freeze

    def purchase(order)
      Payments::Result.new(
        provider: order.payment_provider,
        success: false,
        pending: true,
        status: "created",
        status_detail: "awaiting_customer_wallet",
        external_order_id: "WLT-#{order.public_token.to_s[0, 10].upcase}",
        message: "Enlace de cobro Apple Pay / Google Pay listo para el cliente.",
        params: {
          "mock" => MercadoPagoConfig.mock_mode?,
          "public_token" => order.public_token
        }
      )
    end

    def confirm_mock(order, wallet_type:, outcome: "approved")
      provider = ALLOWED_WALLETS.include?(wallet_type.to_s) ? wallet_type.to_s : "apple_pay"
      approved = outcome.to_s == "approved"
      label = provider == "apple_pay" ? "Apple Pay" : "Google Pay"

      Payments::Result.new(
        provider: provider,
        success: approved,
        pending: false,
        status: approved ? "approved" : "rejected",
        status_detail: approved ? "accredited" : "wallet_declined",
        external_payment_id: "WLT-PAY-#{order.id}-#{SecureRandom.hex(4).upcase}",
        external_order_id: order.external_order_id,
        authorization: approved ? "WLT-#{SecureRandom.hex(3).upcase}" : nil,
        message: approved ? "Pago aprobado con #{label} (Simulación)." : "Pago rechazado con #{label} (Simulación).",
        params: {
          "mock" => true,
          "wallet" => provider,
          "outcome" => outcome.to_s
        }
      )
    end

    def cancel(order)
      Payments::Result.new(
        provider: order.payment_provider,
        success: false,
        pending: false,
        status: "cancelled",
        status_detail: "cancelled_by_merchant",
        external_order_id: order.external_order_id,
        message: "Enlace de cobro Apple Pay / Google Pay cancelado.",
        params: { "cancelled" => true }
      )
    end
  end
end
