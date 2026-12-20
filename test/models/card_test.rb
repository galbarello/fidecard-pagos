require "test_helper"

class CardTest < ActiveSupport::TestCase
  test "can create and find a card by card_number" do
    card = Card.create!(
      store: stores(:foo_store),
      card_number: "99887766",
      first_name: "Ana",
      last_name: "Lopez",
      card_expires_on: Date.new(2030, 12, 1)
    )
    assert_equal card, Card.find_by(card_number: "99887766")
  end
end
