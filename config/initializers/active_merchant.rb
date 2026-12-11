ActiveMerchant::Billing::Base.mode = :test

::GATEWAY = if Rails.env.test?
  ActiveMerchant::Billing::BogusGateway.new
else
  ActiveMerchant::Billing::PaypalGateway.new(
    login: ENV.fetch("paypal_login", "galbar_1300654000_biz_api1.gmail.com"),
    password: ENV.fetch("paypal_pass", "1300654015"),
    signature: ENV.fetch("paypal_signature", "AZ1u9jEqDqRtAkF6403SD7H4g3cxA0bGy-Hl3wQFdNKbv6CzQL8GntEW")
  )
end
