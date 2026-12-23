module Webhooks
  class MercadoPagoController < ApplicationController
    skip_before_action :verify_authenticity_token
    rate_limit to: 120, within: 1.minute, only: :create, with: -> { head :too_many_requests }

    def create
      data_id = params.dig(:data, :id).presence || params["data.id"].presence

      unless valid_signature?(data_id)
        return head :unauthorized
      end

      event_type = params[:type].presence || params[:topic].presence
      case event_type
      when "payment"
        reconcile_payment(data_id)
      when "order"
        reconcile_order(data_id)
      end

      head :ok
    end

    private

    def valid_signature?(data_id)
      Payments::MercadoPagoWebhookVerifier.valid?(
        x_signature: request.headers["X-Signature"],
        x_request_id: request.headers["X-Request-Id"],
        data_id: data_id,
        secret: MercadoPagoConfig.webhook_secret
      )
    end

    def reconcile_payment(payment_id)
      result = if MercadoPagoConfig.mock_mode?
        build_mock_webhook_result(payment_id, provider: "mercado_pago")
      else
        Payments::MercadoPagoGateway.new.fetch_payment(payment_id)
      end
      return unless result

      order = find_order_for_result(result, payment_id: payment_id)
      Orders::ApplyPaymentResult.call(order, result: result, action: "webhook_payment") if order
    end

    def reconcile_order(external_order_id)
      result = if MercadoPagoConfig.mock_mode?
        build_mock_webhook_result(external_order_id, provider: "mercado_pago_qr", is_order: true)
      else
        Payments::MercadoPagoQrGateway.new.fetch_order(external_order_id)
      end
      return unless result

      order = find_order_for_result(result, external_order_id: external_order_id)
      Orders::ApplyPaymentResult.call(order, result: result, action: "webhook_order") if order
    end

    def find_order_for_result(result, payment_id: nil, external_order_id: nil)
      ext_ref = result.params["external_reference"].presence || params.dig(:data, :external_reference).presence
      return Order.find_by(external_reference: ext_ref) if ext_ref.present?
      return Order.find_by(external_order_id: external_order_id) if external_order_id.present?

      if payment_id.present?
        OrderTransaction.find_by(external_payment_id: payment_id.to_s)&.order
      end
    end

    def build_mock_webhook_result(resource_id, provider:, is_order: false)
      outcome = params.dig(:data, :status).presence || "approved"
      approved = outcome.in?(%w[approved processed])
      pending = outcome.in?(%w[in_process pending created])
      normalized_status = approved ? "approved" : (pending ? "in_process" : (outcome == "cancelled" ? "cancelled" : "rejected"))

      Payments::Result.new(
        provider: provider,
        success: approved,
        pending: pending,
        status: normalized_status,
        status_detail: params.dig(:data, :status_detail).presence || (approved ? "accredited" : outcome),
        external_payment_id: is_order ? "MP-MOCK-WH-#{resource_id}" : resource_id.to_s,
        external_order_id: is_order ? resource_id.to_s : nil,
        authorization: approved ? "WH-#{resource_id}" : nil,
        message: "[MOCK WEBHOOK] Estado actualizado a #{normalized_status}.",
        params: {
          "mock" => true,
          "webhook" => true,
          "id" => resource_id.to_s,
          "status" => normalized_status,
          "external_reference" => params.dig(:data, :external_reference)
        }.compact
      )
    end
  end
end
