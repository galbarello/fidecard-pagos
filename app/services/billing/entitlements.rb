module Billing
  # Evaluates a Store's active subscription plan, trial expiration fallback,
  # per-store overrides, feature flags, and monthly usage limits.
  class Entitlements
    def initialize(store, at: Time.current)
      @store = store
      @at = at
    end

    def effective_plan_code
      return "barrio" unless @store.present?

      if @store.plan_status == "trialing"
        return @store.trial_ends_at.present? && @store.trial_ends_at >= @at ? @store.plan_code : "barrio"
      end

      if @store.plan_status == "active"
        return "barrio" if @store.plan_expires_at.present? && @store.plan_expires_at < @at

        return PlanCatalog.plans.key?(@store.plan_code) ? @store.plan_code : "barrio"
      end

      "barrio"
    end

    def plan
      PlanCatalog.find(effective_plan_code)
    end

    def plan_name
      plan.fetch("name")
    end

    def price_ars
      plan.fetch("price_ars").to_i
    end

    def trialing?
      @store&.plan_status == "trialing" && @store.trial_ends_at.present? && @store.trial_ends_at >= @at
    end

    def trial_expired?
      @store&.plan_status == "trialing" && (@store.trial_ends_at.blank? || @store.trial_ends_at < @at)
    end

    def trial_days_remaining
      return 0 unless trialing?

      ((@store.trial_ends_at - @at) / 1.day).ceil.clamp(0, 365)
    end

    def plan_days_remaining
      return nil unless @store.plan_status == "active" && effective_plan_code != "barrio" && @store.plan_expires_at.present?
      return 0 if @store.plan_expires_at <= @at

      ((@store.plan_expires_at - @at) / 1.day).ceil.clamp(0, 365)
    end

    def plan_expiring_soon?(days: 5)
      remaining = plan_days_remaining
      remaining.present? && remaining <= days
    end

    def allows?(feature_key)
      key = feature_key.to_s
      overrides = overrides_hash
      return ActiveModel::Type::Boolean.new.cast(overrides[key]) if overrides.key?(key)

      !!plan.dig("features", key)
    end

    def limit_for(limit_key)
      key = limit_key.to_s
      overrides = overrides_hash
      if overrides.key?(key)
        val = overrides[key]
        return val.nil? ? nil : val.to_i
      end

      val = plan.dig("limits", key)
      val.nil? ? nil : val.to_i
    end

    def monthly_invoices_limit
      limit_for(:monthly_invoices_limit)
    end

    def monthly_invoices_used
      return 0 unless @store.present?

      window = @at.beginning_of_month..@at.end_of_month
      @store.invoices.authorized.facturas.where(emitted_at: window).count
    end

    def monthly_invoices_remaining
      limit = monthly_invoices_limit
      return nil if limit.nil?

      [ limit - monthly_invoices_used, 0 ].max
    end

    def can_emit_invoice?
      limit = monthly_invoices_limit
      return true if limit.nil?

      monthly_invoices_used < limit
    end

    def can_add_fiscal_issuer?
      limit = limit_for(:max_fiscal_issuers)
      return true if limit.nil?

      @store.fiscal_issuers.count < limit
    end

    def max_cashiers
      limit_for(:max_cashiers)
    end

    def active_cashiers_count
      return 0 unless @store.present?

      @store.users.where(role: "cashier", anonymized_at: nil).count
    end

    def can_add_cashier?
      limit = max_cashiers
      return true if limit.nil?

      active_cashiers_count < limit
    end

    private

    def overrides_hash
      raw = @store&.plan_overrides
      raw.is_a?(Hash) ? raw.stringify_keys : {}
    end
  end
end
