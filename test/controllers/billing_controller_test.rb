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

  test "mercado pago mock checkout and mock_approve upgrades barrio to comercio" do
    @store.update!(plan_code: "barrio", plan_status: "active", trial_ends_at: nil)
    sign_in_as @user

    post billing_checkout_path(plan_code: "comercio")
    assert_redirected_to billing_path
    follow_redirect!
    assert_match "MP-PREF-MOCK-", response.body

    post billing_mock_approve_path(plan_code: "comercio")
    assert_redirected_to billing_path
    @store.reload
    assert_equal "comercio", @store.plan_code
    assert_equal "active", @store.plan_status
  end

  test "mercado pago success callback activates plan when external_reference matches store" do
    @store.update!(plan_code: "barrio", plan_status: "active", trial_ends_at: nil)
    sign_in_as @user

    get billing_success_path(
      status: "approved",
      external_reference: "fidecard-plan-#{@store.id}-cooperativa-abcd1234"
    )
    assert_redirected_to billing_path
    @store.reload
    assert_equal "cooperativa", @store.plan_code
    assert_equal "active", @store.plan_status
  end

  test "downgrade switches store back to barrio" do
    sign_in_as @user
    post billing_downgrade_path
    assert_redirected_to billing_path
    @store.reload
    assert_equal "barrio", @store.plan_code
    assert_equal "active", @store.plan_status
  end
end
