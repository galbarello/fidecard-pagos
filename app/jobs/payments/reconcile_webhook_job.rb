module Payments
  # Reconciles Mercado Pago payment & QR order webhooks asynchronously via Solid Queue
  # so the HTTP webhook endpoint responds 200 OK immediately without tying up Puma threads.
  class ReconcileWebhookJob < ApplicationJob
    queue_as :default
    retry_on StandardError, wait: :polynomially_longer, attempts: 5

    def perform(event_type:, data_id:, mock_params: {})
      case event_type.to_s
      when "payment"
        reconcile_payment(data_id, mock_params)
      when "order"
        reconcile_order(data_id, mock_params)
      end
    end

    private

    def reconcile_payment(payment_id, mock_params)
      result = if MercadoPagoConfig.mock_mode?
        build_mock_result(payment_id, provider: "mercado_pago", mock_params: mock_params)
      else
        Payments::MercadoPagoGateway.new.fetch_payment(payment_id)
      end
      return unless result

      order = find_order_for_result(result, payment_id: payment_id, mock_params: mock_params)
      if order
        Orders::ApplyPaymentResult.call(order, result: result, action: "webhook_payment")
      elsif result.success
        ext_ref = result.params["external_reference"].presence || mock_params["external_reference"].presence
        Billing::PlanActivator.activate_from_reference!(ext_ref) if ext_ref&.start_with?("fidecard-plan-")
      end
    end

    def reconcile_order(external_order_id, mock_params)
      result = if MercadoPagoConfig.mock_mode?
        build_mock_result(external_order_id, provider: "mercado_pago_qr", is_order: true, mock_params: mock_params)
      else
        Payments::MercadoPagoQrGateway.new.fetch_order(external_order_id)
      end
      return unless result

      order = find_order_for_result(result, external_order_id: external_order_id, mock_params: mock_params)
      Orders::ApplyPaymentResult.call(order, result: result, action: "webhook_order") if order
    end

    def find_order_for_result(result, payment_id: nil, external_order_id: nil, mock_params: {})
      ext_ref = result.params["external_reference"].presence || mock_params["external_reference"].presence
      return Order.find_by(external_reference: ext_ref) if ext_ref.present?
      return Order.find_by(external_order_id: external_order_id) if external_order_id.present?

      if payment_id.present?
        OrderTransaction.find_by(external_payment_id: payment_id.to_s)&.order
      end
    end

    def build_mock_result(resource_id, provider:, mock_params:, is_order: false)
      outcome = mock_params["status"].presence || "approved"
      approved = outcome.in?(%w[approved processed])
      pending = outcome.in?(%w[in_process pending created])
      normalized_status = approved ? "approved" : (pending ? "in_process" : (outcome == "cancelled" ? "cancelled" : "rejected"))

      Payments::Result.new(
        provider: provider,
        success: approved,
        pending: pending,
        status: normalized_status,
        status_detail: mock_params["status_detail"].presence || (approved ? "accredited" : outcome),
        external_payment_id: is_order ? "MP-MOCK-WH-#{resource_id}" : resource_id.to_s,
        external_order_id: is_order ? resource_id.to_s : nil,
        authorization: approved ? "WH-#{resource_id}" : nil,
        message: "[MOCK WEBHOOK] Estado actualizado a #{normalized_status}.",
        params: {
          "mock" => true,
          "webhook" => true,
          "id" => resource_id.to_s,
          "status" => normalized_status,
          "external_reference" => mock_params["external_reference"]
        }.compact
      )
    end
  end
end
