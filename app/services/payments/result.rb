module Payments
  Result = Data.define(
    :provider,
    :success,
    :pending,
    :status,
    :status_detail,
    :external_payment_id,
    :external_order_id,
    :qr_data,
    :authorization,
    :message,
    :params
  ) do
    def initialize(
      provider:,
      success: false,
      pending: false,
      status: "rejected",
      status_detail: nil,
      external_payment_id: nil,
      external_order_id: nil,
      qr_data: nil,
      authorization: nil,
      message: nil,
      params: {}
    )
      super
    end

    def success?
      !!success
    end

    def pending?
      !!pending
    end
  end
end
