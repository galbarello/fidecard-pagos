require "securerandom"

module Payments
  class CashGateway
    def purchase(order)
      received = order.cash_received.present? ? order.cash_received.to_d : order.amount.to_d
      change = (received - order.amount.to_d).round(2)

      if change < 0
        return Result.new(
          provider: "cash",
          success: false,
          pending: false,
          status: "rejected",
          status_detail: "insufficient_cash",
          message: "El efectivo recibido es menor al total a cobrar.",
          params: {
            "cash_received" => format("%.2f", received),
            "amount" => format("%.2f", order.amount.to_d)
          }
        )
      end

      order.update_columns(
        cash_received: received,
        cash_change: change,
        updated_at: Time.current
      )

      Result.new(
        provider: "cash",
        success: true,
        pending: false,
        status: "approved",
        status_detail: "cash_paid",
        authorization: "CASH-#{SecureRandom.hex(3).upcase}",
        message: "Pago en efectivo registrado correctamente.",
        params: {
          "cash_received" => format("%.2f", received),
          "cash_change" => format("%.2f", change)
        }
      )
    end

    def fetch_status(_order)
      nil
    end

    def cancel(_order)
      nil
    end
  end
end
