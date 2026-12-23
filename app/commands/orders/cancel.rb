module Orders
  class Cancel
    def self.call(order)
      return false unless order.qr_active? || order.wallet_active? || order.transfer_active?

      result = Payments::Gateway.for(order.payment_provider).cancel(order)
      ApplyPaymentResult.call(order, result: result, action: "cancel")
      result.status == "cancelled"
    end
  end
end
