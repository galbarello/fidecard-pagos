require "test_helper"

class CustomersControllerTest < ActionDispatch::IntegrationTest
  setup do
    @foo_user = users(:foo)
    @bar_user = users(:bar)
  end

  test "full CRUD, social network search, JSON lookup, and manual points adjustment" do
    sign_in_as(@foo_user)

    assert_difference("Customer.count") do
      post customers_url, params: {
        customer: {
          name: "Lucía Fernández",
          phone: "+54 9 11 6666-7777",
          document_number: "38123456",
          instagram_handle: "@lucia.f",
          tiktok_handle: "@luciatok"
        }
      }
    end

    customer = Customer.last
    assert_redirected_to customer_url(customer)
    follow_redirect!
    assert_response :success
    assert_includes response.body, "Instagram · @lucia.f"
    assert_includes response.body, "TikTok · @luciatok"

    # Search by social handle
    get customers_url(q: "lucia.f")
    assert_response :success
    assert_includes response.body, "Lucía Fernández"

    # JSON lookup by loyalty_code
    get lookup_customers_url(q: customer.loyalty_code), as: :json
    assert_response :success
    body = JSON.parse(response.body)
    assert_equal 1, body["customers"].size
    assert_equal customer.id, body["customers"].first["id"]

    # Manual points adjustment
    post adjust_points_customer_url(customer), params: { points_delta: 200, note: "Bonus Instagram" }
    assert_redirected_to customer_url(customer)
    assert_equal 200, customer.reload.points_balance
  end

  test "isolates customers strictly per store" do
    bar_customer = Customer.create!(store: stores(:bar_store), name: "Cliente Secreto Bar", phone: "1199998888")

    sign_in_as(@foo_user)

    get customers_url
    assert_response :success
    assert_not_includes response.body, "Cliente Secreto Bar"

    get customer_url(bar_customer)
    assert_response :not_found

    post adjust_points_customer_url(bar_customer), params: { points_delta: 500 }
    assert_response :not_found
    assert_equal 0, bar_customer.reload.points_balance
  end
end
