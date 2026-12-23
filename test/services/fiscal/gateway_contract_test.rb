# frozen_string_literal: true

require "test_helper"

module Fiscal
  # Ensures ArcaMockGateway and ArcaLiveGateway share the exact authorize! keyword contract.
  class GatewayContractTest < ActiveSupport::TestCase
    test "mock and live ARCA gateways expose identical authorize! keyword parameters" do
      mock_params = ArcaMockGateway.instance_method(:authorize!).parameters
      live_params = ArcaLiveGateway.instance_method(:authorize!).parameters

      assert_equal mock_params.sort, live_params.sort
    end

    test "GatewayFactory returns ArcaMockGateway for mock issuers and ArcaLiveGateway for live issuers" do
      store = stores(:foo_store)
      issuer = store.primary_fiscal_issuer

      issuer.arca_environment = "mock"
      assert_instance_of ArcaMockGateway, GatewayFactory.for(issuer)

      issuer.arca_environment = "homologacion"
      assert_instance_of ArcaLiveGateway, GatewayFactory.for(issuer)
    end
  end
end
