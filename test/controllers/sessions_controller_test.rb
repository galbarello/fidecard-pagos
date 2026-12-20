require "test_helper"

class SessionsControllerTest < ActionDispatch::IntegrationTest
  test "should get new" do
    get login_url
    assert_response :success
  end

  test "create with invalid credentials renders new" do
    post sessions_url, params: { login: "foo", password: "wrong" }
    assert_response :unprocessable_content
    assert_nil session[:user_id]
    assert_equal "Usuario o contraseña incorrectos.", flash[:alert]
  end

  test "create with valid credentials logs in user" do
    user = users(:foo)
    post sessions_url, params: { login: user.username, password: "secret" }
    assert_redirected_to root_url
    assert_equal user.id, session[:user_id]
  end

  test "destroy logs out user" do
    sign_in_as(users(:foo))
    get logout_url
    assert_redirected_to root_url
    assert_nil session[:user_id]
  end

  test "redirects back to relative return_to path after login and clears return_to" do
    get products_url
    assert_redirected_to login_url
    assert_equal "/products", session[:return_to]

    user = users(:foo)
    post sessions_url, params: { login: user.username, password: "secret" }
    assert_redirected_to "/products"
    assert_nil session[:return_to]
  end

  test "rate limits excessive login attempts" do
    Rails.cache.clear

    20.times do
      post sessions_url, params: { login: "foo", password: "wrong" }
      assert_response :unprocessable_content
    end

    post sessions_url, params: { login: "foo", password: "wrong" }
    assert_redirected_to login_url
    assert_includes flash[:alert], "Demasiados intentos"
  ensure
    Rails.cache.clear
  end
end
