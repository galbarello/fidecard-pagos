class OrderTransaction < ApplicationRecord
  belongs_to :order
  serialize :params, coder: YAML

  def response=(response)
    self.provider      = "paypal" if provider.blank?
    self.success       = response.success?
    self.status        = response.success? ? "approved" : "rejected"
    self.authorization = response.authorization
    self.message       = response.message
    self.params        = response.params
  rescue ActiveMerchant::ActiveMerchantError => e
    self.provider      = "paypal" if provider.blank?
    self.success       = false
    self.status        = "rejected"
    self.authorization = nil
    self.message       = e.message
    self.params        = {}
  end
end
