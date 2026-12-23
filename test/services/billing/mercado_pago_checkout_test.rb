# frozen_string_literal: true

require "test_helper"

module Billing
  class MercadoPagoCheckoutTest < ActiveSupport::TestCase
    setup do
      @store = stores(:foo_store)
      @back_urls = {
        success: "http://example.test/billing/success",
        failure: "http://example.test/billing/failure",
        pending: "http://example.test/billing"
      }
    end

    test "raises Error when attempting checkout for free barrio plan" do
      error = assert_raises(MercadoPagoCheckout::Error) do
        MercadoPagoCheckout.new(store: @store, plan_code: "barrio", back_urls: @back_urls).call
      end
      assert_match(/gratuito/i, error.message)
    end

    test "returns mock preference without network calls when mock_mode is enabled" do
      MercadoPagoConfig.stubs(:mock_mode?).returns(true)

      result = MercadoPagoCheckout.new(store: @store, plan_code: "comercio", back_urls: @back_urls).call

      assert result.mock
      assert_match(/\AMP-PREF-MOCK-/, result.preference_id)
      assert_match(/\Afidecard-plan-#{@store.id}-comercio-/, result.external_reference)
      assert_equal 14_900, result.amount_ars
      assert_nil result.init_point
    end

    test "creates live preference via Mercadopago SDK when mock_mode is false" do
      MercadoPagoConfig.stubs(:mock_mode?).returns(false)
      MercadoPagoConfig.stubs(:configured?).returns(true)
      MercadoPagoConfig.stubs(:notification_url).returns("https://example.test/webhooks/mercado_pago")

      preference_resource = mock
      preference_resource.expects(:create).with do |payload|
        payload[:items].first[:unit_price] == 29_900.0 &&
          payload[:external_reference].start_with?("fidecard-plan-#{@store.id}-cooperativa-") &&
          payload[:auto_return] == "approved"
      end.returns({ status: 201, response: { "id" => "PREF-LIVE-1", "init_point" => "https://mp.test/checkout/1" } })

      fake_sdk = stub(preference: preference_resource)
      result = MercadoPagoCheckout.new(store: @store, plan_code: "cooperativa", back_urls: @back_urls, sdk: fake_sdk).call

      assert_not result.mock
      assert_equal "PREF-LIVE-1", result.preference_id
      assert_equal "https://mp.test/checkout/1", result.init_point
    end
  end
end
