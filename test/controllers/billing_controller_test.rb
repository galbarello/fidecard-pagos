# frozen_string_literal: true

require "test_helper"

class BillingControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:foo)
    @store = stores(:foo_store)
  end

  test "redirects to login when unauthenticated" do
    get billing_path
    assert_response :redirect
  end

  test "shows current comercio plan and features when authenticated" do
    sign_in_as @user
    get billing_path

    assert_response :success
    assert_match "Comercio", response.body
    assert_match "Barrio", response.body
    assert_match "Cooperativa", response.body
  end

  test "shows trial countdown when store is trialing" do
    @store.update!(plan_code: "comercio", plan_status: "trialing", trial_ends_at: 12.days.from_now)
    sign_in_as @user

    get billing_path
    assert_response :success
    assert_match(/Prueba gratuita/i, response.body)
  end

  test "shows monthly invoice usage on barrio free tier" do
    @store.update!(plan_code: "barrio", plan_status: "active", trial_ends_at: nil)
    Invoice.create!(
      store: @store,
      invoice_type: "factura_c",
      cbte_tipo: 11,
      punto_de_venta: 1,
      cbte_nro: 501,
      status: "authorized",
      total_amount: 2500,
      emitted_at: Time.current,
      public_token: SecureRandom.hex(8)
    )

    sign_in_as @user
    get billing_path

    assert_response :success
    assert_match "1 / 10", response.body
  end
end
