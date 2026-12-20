require "mercadopago"

module Payments
  class MercadoPagoGateway
    STATUS_MESSAGES = {
      "accredited" => "Pago acreditado correctamente.",
      "pending_contingency" => "Estamos procesando el pago. Te avisaremos al finalizar.",
      "pending_review_manual" => "Pago en revisión manual por Mercado Pago.",
      "cc_rejected_bad_filled_card_number" => "Revisá el número de tarjeta.",
      "cc_rejected_bad_filled_date" => "Revisá la fecha de vencimiento.",
      "cc_rejected_bad_filled_other" => "Revisá los datos de la tarjeta.",
      "cc_rejected_bad_filled_security_code" => "Revisá el código de seguridad (CVV).",
      "cc_rejected_call_for_authorize" => "Debés autorizar el pago con tu banco o emisor.",
      "cc_rejected_card_disabled" => "Llamá a tu banco para activar la tarjeta.",
      "cc_rejected_duplicated_payment" => "Ya se registró un pago por ese monto.",
      "cc_rejected_high_risk" => "El pago fue rechazado por seguridad.",
      "cc_rejected_insufficient_amount" => "Fondos insuficientes en la tarjeta.",
      "cc_rejected_max_attempts" => "Llegaste al límite de intentos permitidos.",
      "cc_rejected_other_reason" => "La tarjeta no pudo procesar el pago."
    }.freeze

    def initialize(sdk: nil)
      @sdk = sdk
    end

    def purchase(order)
      ensure_configured!

      payload = {
        transaction_amount: order.amount.to_f.round(2),
        token: order.card_token,
        description: order.description.presence || "Compra Fidecard Pagos ##{order.id}",
        installments: [ (order.finana || 1).to_i, 1 ].max,
        payment_method_id: order.payment_method_id.presence || order.card_type.presence || "visa",
        external_reference: order.external_reference,
        payer: build_payer(order)
      }
      payload[:issuer_id] = order.issuer_id.to_i if order.issuer_id.present?
      payload[:notification_url] = MercadoPagoConfig.notification_url if MercadoPagoConfig.notification_url.present?

      request_options = Mercadopago::RequestOptions.new(
        custom_headers: { "x-idempotency-key" => order.external_reference }
      )

      response = client.payment.create(payload, request_options: request_options)
      build_result(response)
    rescue StandardError => e
      Result.new(
        provider: "mercado_pago",
        success: false,
        pending: false,
        status: "rejected",
        status_detail: "sdk_error",
        message: "Error de comunicación con Mercado Pago: #{e.message}",
        params: { "error" => e.message }
      )
    end

    def fetch_payment(payment_id)
      ensure_configured!
      response = client.payment.get(payment_id.to_s)
      build_result(response)
    rescue StandardError => e
      Result.new(
        provider: "mercado_pago",
        success: false,
        pending: false,
        status: "rejected",
        status_detail: "sdk_error",
        message: "Error al consultar el pago en Mercado Pago: #{e.message}",
        params: { "error" => e.message }
      )
    end

    def fetch_status(order)
      payment_id = order.transactions.where.not(external_payment_id: nil).last&.external_payment_id
      return nil if payment_id.blank?

      fetch_payment(payment_id)
    end

    def cancel(_order)
      nil
    end

    private

    def client
      @sdk ||= Mercadopago::SDK.new(MercadoPagoConfig.access_token)
    end

    def ensure_configured!
      return if MercadoPagoConfig.access_token.present? || @sdk.present?

      raise "MERCADO_PAGO_ACCESS_TOKEN no está configurado."
    end

    def build_payer(order)
      payer = { email: order.payer_email }
      if order.payer_identification_type.present? && order.payer_identification_number.present?
        payer[:identification] = {
          type: order.payer_identification_type,
          number: order.payer_identification_number
        }
      end
      payer
    end

    def build_result(raw)
      http_status = raw[:status].to_i
      body = raw[:response].is_a?(Hash) ? raw[:response] : {}
      mp_status = body["status"].to_s
      detail = body["status_detail"].to_s

      if http_status >= 200 && http_status < 300 && mp_status.present?
        approved = mp_status == "approved"
        pending = mp_status.in?(%w[in_process pending authorized])
        normalized_status = approved ? "approved" : (pending ? "in_process" : "rejected")

        Result.new(
          provider: "mercado_pago",
          success: approved,
          pending: pending,
          status: normalized_status,
          status_detail: detail.presence,
          external_payment_id: body["id"]&.to_s,
          authorization: body["authorization_code"].presence || body["id"]&.to_s,
          message: STATUS_MESSAGES[detail] || body["message"].presence || mp_status,
          params: sanitize_params(body)
        )
      else
        error_msg = body["message"].presence || "Error HTTP #{http_status} desde Mercado Pago"
        Result.new(
          provider: "mercado_pago",
          success: false,
          pending: false,
          status: "rejected",
          status_detail: body["error"].presence || "api_error",
          message: error_msg,
          params: sanitize_params(body)
        )
      end
    end

    def sanitize_params(body)
      body.slice("id", "status", "status_detail", "payment_method_id", "payment_type_id",
                 "installments", "transaction_amount", "currency_id", "date_approved",
                 "external_reference", "authorization_code", "message", "error")
    end
  end
end
