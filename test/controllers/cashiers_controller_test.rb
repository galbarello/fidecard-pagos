# frozen_string_literal: true

require "test_helper"

class CashiersControllerTest < ActionDispatch::IntegrationTest
  setup do
    @owner = users(:foo)
    @store = stores(:foo_store)
    @other_store = stores(:bar_store)
  end

  test "owner can create, reset password, and disable a cashier" do
    sign_in_as @owner

    assert_difference -> { @store.users.where(role: "cashier", anonymized_at: nil).count }, 1 do
      post store_cashiers_path, params: {
        cashier: {
          nombre: "Sofía Caja",
          username: "sofia_caja",
          email: "sofia@comercio.test",
          password: "secret123"
        }
      }
    end
    assert_redirected_to edit_current_user_path

    cashier = @store.users.find_by!(username: "sofia_caja")
    assert_equal "cashier", cashier.role
    assert_equal @store.name, cashier.comercio
    assert User.authenticate("sofia_caja", "secret123")

    patch reset_password_store_cashier_path(cashier), params: { password: "newpass99" }
    assert_redirected_to edit_current_user_path
    assert_nil User.authenticate("sofia_caja", "secret123")
    assert User.authenticate("sofia_caja", "newpass99")

    delete store_cashier_path(cashier)
    assert_redirected_to edit_current_user_path
    cashier.reload
    assert cashier.anonymized_at.present?
    assert_nil User.authenticate("sofia_caja", "newpass99")
  end

  test "barrio plan enforces 1 active cashier limit" do
    @store.update!(plan_code: "barrio", plan_status: "active", trial_ends_at: nil)
    @store.users.create!(
      comercio: @store.name,
      nombre: "Cajero Uno",
      username: "cajero_uno",
      email: "cajero_uno@test.local",
      password: "secret",
      password_confirmation: "secret",
      role: "cashier"
    )

    sign_in_as @owner
    assert_no_difference -> { @store.users.count } do
      post store_cashiers_path, params: {
        cashier: {
          nombre: "Cajero Dos",
          username: "cajero_dos",
          email: "cajero_dos@test.local",
          password: "secret"
        }
      }
    end
    assert_redirected_to edit_current_user_path
    assert_match(/permite hasta 1 cajero/, flash[:alert])
  end

  test "owner cannot manage cashiers belonging to another store" do
    other_cashier = @other_store.users.create!(
      comercio: @other_store.name,
      nombre: "Ajeno",
      username: "ajeno_caja",
      email: "ajeno@test.local",
      password: "secret",
      password_confirmation: "secret",
      role: "cashier"
    )

    sign_in_as @owner
    patch reset_password_store_cashier_path(other_cashier), params: { password: "hacked99" }
    assert_response :not_found

    delete store_cashier_path(other_cashier)
    assert_response :not_found
    assert_nil other_cashier.reload.anonymized_at
  end

  test "cashier is blocked from owner-only endpoints but can operate POS" do
    cashier = @store.users.create!(
      comercio: @store.name,
      nombre: "Lucía Cajera",
      username: "lucia_caja",
      email: "lucia@test.local",
      password: "secret",
      password_confirmation: "secret",
      role: "cashier"
    )

    sign_in_as cashier

    get cashier_path
    assert_response :success

    get fiscal_path
    assert_redirected_to root_path

    get billing_path
    assert_redirected_to root_path

    post loyalty_rules_path, params: { loyalty_rule: { name: "Test" } }
    assert_redirected_to root_path

    post close_store_account_path
    assert_redirected_to root_path

    post store_cashiers_path, params: { cashier: { nombre: "X", username: "x", email: "x@test.local", password: "secret" } }
    assert_redirected_to root_path
  end
end
