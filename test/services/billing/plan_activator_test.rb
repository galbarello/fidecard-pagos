# frozen_string_literal: true

require "test_helper"

module Billing
  class PlanActivatorTest < ActiveSupport::TestCase
    setup do
      @store = stores(:foo_store)
    end

    test "activate! upgrades store to paid plan with 30-day expiration and clears trial" do
      @store.update!(plan_code: "comercio", plan_status: "trialing", trial_ends_at: 5.days.from_now)

      PlanActivator.activate!(store: @store, plan_code: "cooperativa")
      @store.reload

      assert_equal "cooperativa", @store.plan_code
      assert_equal "active", @store.plan_status
      assert_nil @store.trial_ends_at
      assert @store.plan_expires_at > 29.days.from_now
    end

    test "activate! downgrades to barrio with nil expiration" do
      PlanActivator.activate!(store: @store, plan_code: "barrio")
      @store.reload

      assert_equal "barrio", @store.plan_code
      assert_equal "active", @store.plan_status
      assert_nil @store.plan_expires_at
    end

    test "activate! raises on unknown plan code" do
      assert_raises(ArgumentError) do
        PlanActivator.activate!(store: @store, plan_code: "enterprise_xyz")
      end
    end

    test "activate_from_reference! activates matching store and ignores malformed refs" do
      @store.update!(plan_code: "barrio", plan_status: "active")

      assert_nil PlanActivator.activate_from_reference!("ORD-12345")
      assert_nil PlanActivator.activate_from_reference!("fidecard-plan-999999-comercio-abcd1234")

      activated = PlanActivator.activate_from_reference!("fidecard-plan-#{@store.id}-comercio-abcd1234")
      assert_equal @store, activated
      assert_equal "comercio", @store.reload.plan_code
    end
  end
end
