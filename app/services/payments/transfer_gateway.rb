module Payments
  class TransferGateway
    def purchase(order)
      Payments::Result.new(
        provider: "transfer",
        success: false,
        pending: true,
        status: "created",
        status_detail: "awaiting_bank_transfer",
        external_order_id: "TRF-#{order.id}-#{SecureRandom.hex(2).upcase}",
        message: "Esperando acreditación de transferencia bancaria (Alias / CVU).",
        params: {
          "transfer_alias" => order.store&.transfer_alias,
          "transfer_cvu" => order.store&.transfer_cvu
        }.compact
      )
    end

    def confirm(order, reference: nil)
      ref = reference.to_s.strip.presence
      Payments::Result.new(
        provider: "transfer",
        success: true,
        pending: false,
        status: "approved",
        status_detail: "transfer_confirmed_by_merchant",
        external_payment_id: "TRF-CONF-#{order.id}-#{SecureRandom.hex(3).upcase}",
        external_order_id: order.external_order_id,
        authorization: ref || "TRF-#{order.id}",
        message: ref ? "Transferencia confirmada (Comprobante: #{ref})." : "Transferencia bancaria confirmada por el comercio.",
        params: {
          "confirmed_by_merchant" => true,
          "reference" => ref
        }.compact
      )
    end

    def cancel(order)
      Payments::Result.new(
        provider: "transfer",
        success: false,
        pending: false,
        status: "cancelled",
        status_detail: "cancelled_by_merchant",
        external_order_id: order.external_order_id,
        message: "Cobro por transferencia cancelado.",
        params: { "cancelled" => true }
      )
    end
  end
end
