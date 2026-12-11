require "test_helper"

class UsersControllerTest < ActionDispatch::IntegrationTest
  test "should get new" do
    get signup_url
    assert_response :success
  end

  test "create invalid user renders new" do
    post users_url, params: { user: { username: "" } }
    assert_response :unprocessable_content
  end

  test "create valid user signs up and logs in" do
    assert_difference("User.count") do
      post users_url, params: {
        user: {
          comercio: "Nuevo Comercio",
          nombre: "Nuevo Usuario",
          username: "newuser",
          email: "newuser@example.com",
          password: "secret",
          password_confirmation: "secret"
        }
      }
    end
    assert_redirected_to root_url
    assert_equal User.last.id, session[:user_id]
  end

  test "edit without user redirects to login" do
    get edit_current_user_url
    assert_redirected_to login_url
  end

  test "edit when logged in renders edit" do
    sign_in_as(users(:foo))
    get edit_current_user_url
    assert_response :success
  end

  test "update without user redirects to login" do
    patch user_url(users(:foo)), params: { user: { nombre: "Changed" } }
    assert_redirected_to login_url
  end

  test "update invalid renders edit" do
    sign_in_as(users(:foo))
    patch user_url(users(:foo)), params: { user: { username: "" } }
    assert_response :unprocessable_content
  end

  test "update valid redirects to root" do
    sign_in_as(users(:foo))
    patch user_url(users(:foo)), params: { user: { nombre: "Nombre Actualizado" } }
    assert_redirected_to root_url
    assert_equal "Nombre Actualizado", users(:foo).reload.nombre
  end
end
