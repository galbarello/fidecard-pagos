require "test_helper"

class OrdersControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:foo)
  end

  test "redirects to login when not authenticated" do
    get root_url
    assert_redirected_to login_url
  end

  test "should get new when logged in" do
    sign_in_as(@user)
    get new_order_url
    assert_response :success
    assert_select "h1", "Pago Electrónico"
  end

  test "validates existing card via Validar submit" do
    sign_in_as(@user)
    card = cards(:one)
    post orders_url, params: { commit: "Validar", order: { card_number: card.card_number } }
    assert_response :success
    assert_select "input#order_first_name[value=?]", card.first_name
    assert_select "input#order_last_name[value=?]", card.last_name
  end

  test "renders new with unprocessable_content on invalid order" do
    sign_in_as(@user)
    post orders_url, params: { order: { amount: "" } }
    assert_response :unprocessable_content
  end

  test "processes approved order and renders success" do
    sign_in_as(@user)
    assert_difference("Order.count") do
      post orders_url, params: {
        order: {
          card_number: "1",
          card_verification: "123",
          amount: 100,
          first_name: "Juan",
          last_name: "Perez",
          card_type: "visa",
          card_expires_on: 2.years.from_now.to_date,
          finana: 1
        }
      }
    end
    assert_response :success
    assert_includes response.body, "Transaccion Aprobada"
  end

  test "processes declined order and renders failure" do
    sign_in_as(@user)
    assert_difference("Order.count") do
      post orders_url, params: {
        order: {
          card_number: "2",
          card_verification: "123",
          amount: 100,
          first_name: "Juan",
          last_name: "Perez",
          card_type: "visa",
          card_expires_on: 2.years.from_now.to_date,
          finana: 1
        }
      }
    end
    assert_response :success
    assert_includes response.body, "Error en el proceso"
  end
end
