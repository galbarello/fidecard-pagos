# frozen_string_literal: true

require "test_helper"

module Payments
  class ReconcileWebhookJobTest < ActiveSupport::TestCase
    setup do
      @store = stores(:foo_store)
      @user = users(:foo)
    end

    test "reconciles approved payment webhook for an Order" do
      order = Order.create!(
        store: @store,
        user: @user,
        amount: 1800,
        status: "pending",
        payment_provider: "mercado_pago",
        card_token: "TOK-MOCK-1",
        payer_email: "buyer@example.com",
        external_reference: "ORD-HOOK-#{SecureRandom.hex(4)}"
      )

      ReconcileWebhookJob.perform_now(
        event_type: "payment",
        data_id: "MP-HOOK-1",
        mock_params: { "status" => "approved", "external_reference" => order.external_reference }
      )

      assert_equal "approved", order.reload.status
      assert_equal "webhook_payment", order.transactions.last.action
    end

    test "reconciles approved payment webhook for a fidecard-plan billing upgrade" do
      @store.update!(plan_code: "barrio", plan_status: "active", trial_ends_at: nil)
      ext_ref = "fidecard-plan-#{@store.id}-comercio-deadbeef"

      ReconcileWebhookJob.perform_now(
        event_type: "payment",
        data_id: "MP-BILL-1",
        mock_params: { "status" => "approved", "external_reference" => ext_ref }
      )

      @store.reload
      assert_equal "comercio", @store.plan_code
      assert_equal "active", @store.plan_status
    end

    test "does not upgrade plan when billing webhook status is rejected" do
      @store.update!(plan_code: "barrio", plan_status: "active", trial_ends_at: nil)
      ext_ref = "fidecard-plan-#{@store.id}-cooperativa-deadbeef"

      ReconcileWebhookJob.perform_now(
        event_type: "payment",
        data_id: "MP-BILL-2",
        mock_params: { "status" => "rejected", "external_reference" => ext_ref }
      )

      assert_equal "barrio", @store.reload.plan_code
    end
  end
end
