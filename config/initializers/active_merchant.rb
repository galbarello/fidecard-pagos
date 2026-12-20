ActiveMerchant::Billing::Base.mode = :test

paypal_login     = ENV["paypal_login"].presence
paypal_pass      = ENV["paypal_pass"].presence
paypal_signature = ENV["paypal_signature"].presence

::GATEWAY = if Rails.env.test? || paypal_login.blank? || paypal_pass.blank? || paypal_signature.blank?
  ActiveMerchant::Billing::BogusGateway.new
else
  ActiveMerchant::Billing::PaypalGateway.new(
    login: paypal_login,
    password: paypal_pass,
    signature: paypal_signature
  )
end
