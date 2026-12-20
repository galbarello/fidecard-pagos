module Payments
  class ActiveMerchantGateway
    def purchase(order)
      response = ::GATEWAY.purchase(order.price_in_cents, order.credit_card, order.purchase_options)
      Result.new(
        provider: "paypal",
        success: response.success?,
        pending: false,
        status: response.success? ? "approved" : "rejected",
        status_detail: response.success? ? "approved" : "declined",
        authorization: response.authorization,
        message: response.message,
        params: response.params || {}
      )
    rescue ActiveMerchant::ActiveMerchantError => e
      Result.new(
        provider: "paypal",
        success: false,
        pending: false,
        status: "rejected",
        status_detail: "gateway_error",
        message: e.message,
        params: {}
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
