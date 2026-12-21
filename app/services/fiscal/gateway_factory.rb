module Fiscal
  # Selects the live ARCA WSAA/WSFEv1 gateway or the offline mock gateway per FiscalIssuer.
  class GatewayFactory
    def self.for(issuer)
      if issuer&.live_arca?
        ArcaLiveGateway.new
      else
        ArcaMockGateway.new
      end
    end
  end
end
