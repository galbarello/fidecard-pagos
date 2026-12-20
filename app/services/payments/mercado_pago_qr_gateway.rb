require "net/http"
require "json"
require "securerandom"

module Payments
  # Integrates Mercado Pago's unified Orders API (POST /v1/orders with type: "qr", mode: "dynamic").
  # In Argentina (BCRA Transferencias 3.0), the returned EMVCo qr_data is interoperable with
  # Mercado Pago, MODO, Uala, Personal Pay, Brubank, and bank mobile apps.
  class MercadoPagoQrGateway
    def initialize(http_client: nil)
      @http_client = http_client
    end

    def purchase(order)
      pos_id = order.store&.effective_mercado_pago_pos_id || MercadoPagoConfig.pos_id
      ensure_configured!(pos_id: pos_id)

      amount_str = format("%.2f", order.amount.to_d)
      description = order.description.presence || "Compra Fidecard Pagos ##{order.id}"

      payload = {
        type: "qr",
        external_reference: order.external_reference,
        total_amount: amount_str,
        description: description,
        items: [
          {
            title: description,
            unit_price: amount_str,
            quantity: 1,
            unit_measure: "unit",
            total_amount: amount_str
          }
        ],
        config: {
          qr: {
            mode: "dynamic",
            external_pos_id: pos_id
          }
        }
      }

      status_code, body = request(
        :post,
        "/v1/orders",
        body: payload,
        idempotency_key: order.external_reference
      )

      build_order_result(status_code, body)
    rescue StandardError => e
      error_result("Error al generar QR en Mercado Pago: #{e.message}", e.message)
    end

    def fetch_order(external_order_id)
      ensure_configured!
      status_code, body = request(:get, "/v1/orders/#{external_order_id}")
      build_order_result(status_code, body)
    rescue StandardError => e
      error_result("Error al consultar orden QR: #{e.message}", e.message)
    end

    def fetch_status(order)
      return nil if order.external_order_id.blank?

      fetch_order(order.external_order_id)
    end

    def cancel(order)
      ensure_configured!
      return error_result("Orden QR sin identificador externo.", "missing_order_id") if order.external_order_id.blank?

      status_code, body = request(
        :post,
        "/v1/orders/#{order.external_order_id}/cancel",
        idempotency_key: SecureRandom.uuid
      )

      if status_code >= 200 && status_code < 300
        Result.new(
          provider: "mercado_pago_qr",
          success: false,
          pending: false,
          status: "cancelled",
          status_detail: "cancelled_by_merchant",
          external_order_id: order.external_order_id,
          message: "Orden QR cancelada por el comercio.",
          params: body.slice("id", "status", "status_detail", "external_reference")
        )
      else
        error_result(body["message"].presence || "No se pudo cancelar la orden QR (HTTP #{status_code}).", body["error"])
      end
    rescue StandardError => e
      error_result("Error al cancelar orden QR: #{e.message}", e.message)
    end

    private

    def ensure_configured!(pos_id: MercadoPagoConfig.pos_id)
      return if @http_client.present?
      raise "MERCADO_PAGO_ACCESS_TOKEN no está configurado." if MercadoPagoConfig.access_token.blank?
      raise "MERCADO_PAGO_POS_ID no está configurado." if pos_id.blank?
    end

    def request(method, path, body: nil, idempotency_key: nil)
      if @http_client
        return @http_client.call(method, path, body: body, idempotency_key: idempotency_key)
      end

      uri = URI.join(MercadoPagoConfig::API_BASE_URL, path)
      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = true
      http.open_timeout = 5
      http.read_timeout = 15

      req = case method
      when :get then Net::HTTP::Get.new(uri)
      when :post then Net::HTTP::Post.new(uri)
      else raise ArgumentError, "Unsupported HTTP method: #{method}"
      end

      req["Authorization"] = "Bearer #{MercadoPagoConfig.access_token}"
      req["Content-Type"] = "application/json"
      req["X-Idempotency-Key"] = idempotency_key if idempotency_key.present?
      req.body = JSON.generate(body) if body

      response = http.request(req)
      parsed = response.body.present? ? JSON.parse(response.body) : {}
      [ response.code.to_i, parsed ]
    end

    def build_order_result(status_code, body)
      body = {} unless body.is_a?(Hash)

      unless status_code >= 200 && status_code < 300
        msg = body["message"].presence || body.dig("errors", 0, "message") || "Error HTTP #{status_code} desde Mercado Pago"
        return error_result(msg, body["error"].presence || "api_error", body)
      end

      mp_status = body["status"].to_s
      detail = body["status_detail"].to_s
      payment = body.dig("transactions", "payments", 0) || {}
      payment_id = payment["id"]&.to_s
      qr_data = body.dig("type_response", "qr_data")

      case mp_status
      when "processed"
        Result.new(
          provider: "mercado_pago_qr",
          success: true,
          pending: false,
          status: "approved",
          status_detail: detail.presence || "accredited",
          external_order_id: body["id"]&.to_s,
          external_payment_id: payment_id,
          qr_data: qr_data,
          authorization: payment_id || body["id"]&.to_s,
          message: "Pago QR acreditado correctamente.",
          params: sanitize_params(body, payment)
        )
      when "created", "action_required", "in_process"
        Result.new(
          provider: "mercado_pago_qr",
          success: false,
          pending: true,
          status: mp_status == "in_process" ? "in_process" : "created",
          status_detail: detail.presence || "waiting_for_scan",
          external_order_id: body["id"]&.to_s,
          external_payment_id: payment_id,
          qr_data: qr_data,
          message: "QR dinámico listo para escanear con Mercado Pago, MODO o apps bancarias.",
          params: sanitize_params(body, payment)
        )
      when "canceled", "cancelled"
        Result.new(
          provider: "mercado_pago_qr",
          success: false,
          pending: false,
          status: "cancelled",
          status_detail: detail.presence || "cancelled",
          external_order_id: body["id"]&.to_s,
          message: "La orden QR fue cancelada.",
          params: sanitize_params(body, payment)
        )
      when "expired"
        Result.new(
          provider: "mercado_pago_qr",
          success: false,
          pending: false,
          status: "expired",
          status_detail: detail.presence || "expired",
          external_order_id: body["id"]&.to_s,
          message: "El código QR expiró.",
          params: sanitize_params(body, payment)
        )
      else
        Result.new(
          provider: "mercado_pago_qr",
          success: false,
          pending: false,
          status: "rejected",
          status_detail: detail.presence || mp_status,
          external_order_id: body["id"]&.to_s,
          external_payment_id: payment_id,
          message: body["message"].presence || "El pago QR fue rechazado (#{mp_status}).",
          params: sanitize_params(body, payment)
        )
      end
    end

    def sanitize_params(body, payment)
      body.slice("id", "type", "status", "status_detail", "total_amount", "external_reference")
          .merge(payment.present? ? { "payment_id" => payment["id"], "payment_status" => payment["status"] } : {})
    end

    def error_result(message, detail = "api_error", body = {})
      Result.new(
        provider: "mercado_pago_qr",
        success: false,
        pending: false,
        status: "rejected",
        status_detail: detail,
        message: message,
        params: body.is_a?(Hash) ? body.slice("message", "error", "errors") : {}
      )
    end
  end
end
