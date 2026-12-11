class Order < ApplicationRecord
  has_many :transactions, class_name: "OrderTransaction"

  validates :card_number, presence: true
  validates :card_verification, presence: true, length: { in: 3..4 }
  validates :amount, presence: true, numericality: true

  attr_accessor :card_number, :card_verification

  def purchase
    response = GATEWAY.purchase(price_in_cents, credit_card, purchase_options)
    transactions.create!(action: "purchase", amount: price_in_cents, response: response)
    response.success?
  end

  def price_in_cents
    (amount * 100).round
  end

  private

  def purchase_options
    {
      ip: ip_address,
      billing_address: {
        name: "Ryan Bates",
        address1: "123 Main St.",
        city: "New York",
        state: "NY",
        country: "US",
        zip: "10001"
      }
    }
  end

  def validate_card
    unless credit_card.valid?
      credit_card.errors.full_messages.each do |message|
        errors.add(:base, message)
      end
    end
  end

  def credit_card
    @credit_card ||= ActiveMerchant::Billing::CreditCard.new(
      brand: card_type,
      number: card_number,
      verification_value: card_verification,
      month: card_expires_on&.month,
      year: card_expires_on&.year,
      first_name: first_name,
      last_name: last_name
    )
  end
end
