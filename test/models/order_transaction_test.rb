require "test_helper"

class OrderTransactionTest < ActiveSupport::TestCase
  test "serializes params hash and records gateway result fields" do
    tx = orders(:one).transactions.create!(
      action: "purchase",
      provider: "mercado_pago",
      amount: 1000,
      status: "approved",
      success: true,
      authorization: "AUTH123",
      message: "Approved",
      params: { "code" => "00" }
    )
    tx.reload

    assert tx.success?
    assert_equal "AUTH123", tx.authorization
    assert_equal "Approved", tx.message
    assert_equal({ "code" => "00" }, tx.params)
  end
end
