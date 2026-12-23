# frozen_string_literal: true

require "test_helper"

module Payments
  # Ensures Mock and Live payment gateways expose identical public interfaces and Result contracts.
  class GatewayContractTest < ActiveSupport::TestCase
    GATEWAY_CLASSES = [
      Payments::CashGateway,
      Payments::TransferGateway,
      Payments::ExpressWalletGateway,
      Payments::MercadoPagoMockGateway,
      Payments::MercadoPagoGateway,
      Payments::MercadoPagoQrGateway
    ].freeze

    MERCADO_PAGO_GATEWAYS = [
      Payments::MercadoPagoMockGateway,
      Payments::MercadoPagoGateway,
      Payments::MercadoPagoQrGateway
    ].freeze

    test "all payment gateways respond to purchase and cancel" do
      GATEWAY_CLASSES.each do |klass|
        gateway = klass.new
        assert_respond_to gateway, :purchase, "#{klass} must implement #purchase(order)"
        assert_respond_to gateway, :cancel, "#{klass} must implement #cancel(order)"
      end
    end

    test "all mercado pago gateways respond to fetch_status" do
      MERCADO_PAGO_GATEWAYS.each do |klass|
        gateway = klass.new
        assert_respond_to gateway, :fetch_status, "#{klass} must implement #fetch_status(order)"
      end
    end

    test "mock and cash/transfer gateways return Payments::Result instances" do
      store = stores(:foo_store)
      user = users(:foo)

      {
        "cash" => [ Payments::CashGateway.new, { cash_received: 1000 } ],
        "transfer" => [ Payments::TransferGateway.new, {} ],
        "mercado_pago" => [ Payments::MercadoPagoMockGateway.new, { card_token: "TOK-1", payer_email: "buyer@example.com" } ],
        "mercado_pago_qr" => [ Payments::MercadoPagoMockGateway.new, {} ]
      }.each do |provider, (gateway, extra)|
        order = Order.create!(
          {
            store: store,
            user: user,
            amount: 1000,
            payment_provider: provider,
            external_reference: "CONTRACT-#{provider}-#{SecureRandom.hex(4)}"
          }.merge(extra)
        )
        result = gateway.purchase(order)
        assert_instance_of Payments::Result, result, "#{gateway.class}#purchase must return Payments::Result"
        assert_includes %w[approved created pending in_process rejected cancelled], result.status
      end
    end
  end
end
