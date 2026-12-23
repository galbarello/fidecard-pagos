module Orders
  class RefreshStatus
    def self.call(order)
      return order if order.terminal? || !order.mercado_pago?

      result = Payments::Gateway.for(order.payment_provider).fetch_status(order)
      ApplyPaymentResult.call(order, result: result, action: "status_check") if result
      order
    end
  end
end
