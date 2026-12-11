require "test_helper"

class OrderTransactionTest < ActiveSupport::TestCase
  test "serializes params hash and records gateway response" do
    response = ActiveMerchant::Billing::Response.new(
      true,
      "Approved",
      { "code" => "00" },
      authorization: "AUTH123"
    )
    tx = orders(:one).transactions.create!(action: "purchase", amount: 1000, response: response)
    tx.reload

    assert tx.success?
    assert_equal "AUTH123", tx.authorization
    assert_equal "Approved", tx.message
    assert_equal({ "code" => "00" }, tx.params)
  end
end
