module Orders
  class ConfirmTransfer
    def self.call(order, reference: nil)
      return false unless order.transfer_active?

      result = Payments::TransferGateway.new.confirm(order, reference: reference)
      ApplyPaymentResult.call(order, result: result, action: "transfer_confirm")
      result.success?
    end
  end
end
