require "test_helper"

class CardsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @card = cards(:one)
    @user = users(:foo)
  end

  test "redirects when not logged in" do
    get cards_url
    assert_redirected_to login_url
  end

  test "should get index" do
    sign_in_as(@user)
    get cards_url
    assert_response :success
  end

  test "should get new" do
    sign_in_as(@user)
    get new_card_url
    assert_response :success
  end

  test "should create card" do
    sign_in_as(@user)
    assert_difference("Card.count") do
      post cards_url, params: {
        card: {
          card_number: "98765432",
          first_name: "Carlos",
          last_name: "Ruiz",
          card_expires_on: Date.new(2030, 5, 1)
        }
      }
    end

    assert_redirected_to card_url(Card.last)
  end

  test "should show card" do
    sign_in_as(@user)
    get card_url(@card)
    assert_response :success
  end

  test "should get edit" do
    sign_in_as(@user)
    get edit_card_url(@card)
    assert_response :success
  end

  test "should update card" do
    sign_in_as(@user)
    patch card_url(@card), params: {
      card: {
        first_name: "UpdatedName"
      }
    }
    assert_redirected_to card_url(@card)
    assert_equal "UpdatedName", @card.reload.first_name
  end

  test "should destroy card" do
    sign_in_as(@user)
    assert_difference("Card.count", -1) do
      delete card_url(@card)
    end

    assert_redirected_to cards_url
  end
end
