# frozen_string_literal: true

require "mercadopago"
require "securerandom"

module Billing
  # Creates a Mercado Pago Checkout Pro preference for upgrading a Store's plan,
  # or returns an offline mock preference when MercadoPagoConfig.mock_mode? is active.
  class MercadoPagoCheckout
    Error = Class.new(StandardError)
    CheckoutResult = Data.define(:mock, :preference_id, :init_point, :external_reference, :plan_code, :plan_name, :amount_ars)

    def initialize(store:, plan_code:, back_urls:, sdk: nil)
      @store = store
      @plan_code = plan_code.to_s
      @back_urls = back_urls
      @sdk = sdk
    end

    def call
      plan = PlanCatalog.find(@plan_code)
      amount_ars = plan.fetch("price_ars").to_i
      raise Error, "El plan #{@plan_code} es gratuito y no requiere pago." if amount_ars <= 0

      external_reference = "fidecard-plan-#{@store.id}-#{@plan_code}-#{SecureRandom.hex(4)}"

      if MercadoPagoConfig.mock_mode?
        return CheckoutResult.new(
          mock: true,
          preference_id: "MP-PREF-MOCK-#{SecureRandom.hex(4).upcase}",
          init_point: nil,
          external_reference: external_reference,
          plan_code: @plan_code,
          plan_name: plan.fetch("name"),
          amount_ars: amount_ars
        )
      end

      raise Error, "MERCADOPAGO_ACCESS_TOKEN no está configurado." unless MercadoPagoConfig.configured?

      payload = {
        items: [
          {
            title: "Fidecard Pagos · #{plan.fetch('name')} (30 días)",
            quantity: 1,
            currency_id: "ARS",
            unit_price: amount_ars.to_f
          }
        ],
        external_reference: external_reference,
        back_urls: @back_urls,
        auto_return: "approved"
      }
      payload[:notification_url] = MercadoPagoConfig.notification_url if MercadoPagoConfig.notification_url.present?

      response = client.preference.create(payload)
      body = response[:response] || response["response"] || {}
      status = (response[:status] || response["status"]).to_i

      unless status.between?(200, 299) && (body["init_point"].present? || body["sandbox_init_point"].present?)
        raise Error, body["message"] || "No se pudo iniciar el checkout en Mercado Pago."
      end

      CheckoutResult.new(
        mock: false,
        preference_id: body["id"],
        init_point: body["init_point"].presence || body["sandbox_init_point"],
        external_reference: external_reference,
        plan_code: @plan_code,
        plan_name: plan.fetch("name"),
        amount_ars: amount_ars
      )
    rescue Error
      raise
    rescue StandardError => e
      raise Error, "Error de comunicación con Mercado Pago: #{e.message}"
    end

    private

    def client
      @sdk ||= Mercadopago::SDK.new(MercadoPagoConfig.access_token)
    end
  end
end
