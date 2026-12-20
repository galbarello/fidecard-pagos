module Payments
  class Gateway
    def self.for(provider)
      case provider.to_s
      when "cash"
        CashGateway.new
      when "mercado_pago"
        MercadoPagoConfig.mock_mode? ? MercadoPagoMockGateway.new : MercadoPagoGateway.new
      when "mercado_pago_qr"
        MercadoPagoConfig.mock_mode? ? MercadoPagoMockGateway.new : MercadoPagoQrGateway.new
      else
        raise ArgumentError, "Unsupported payment provider: #{provider.inspect}"
      end
    end
  end
end
