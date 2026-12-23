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
      if event_type.in?(%w[payment order]) && data_id.present?
        Payments::ReconcileWebhookJob.perform_later(
          event_type: event_type,
          data_id: data_id.to_s,
          mock_params: MercadoPagoConfig.mock_mode? ? mock_webhook_params : {}
        )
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

    def mock_webhook_params
      {
        "status" => params.dig(:data, :status).presence,
        "status_detail" => params.dig(:data, :status_detail).presence,
        "external_reference" => params.dig(:data, :external_reference).presence
      }.compact
    end
  end
end
