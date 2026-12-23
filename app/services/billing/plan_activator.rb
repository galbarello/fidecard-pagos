# frozen_string_literal: true

module Billing
  # Activates or downgrades a Store's subscription plan after payment approval
  # (via Mercado Pago Checkout Pro, webhook reconciliation, or mock simulation).
  class PlanActivator
    REFERENCE_PATTERN = /\Afidecard-plan-(\d+)-([a-z_]+)-[a-f0-9]+\z/

    def self.activate!(store:, plan_code:, duration: 30.days)
      code = plan_code.to_s
      raise ArgumentError, "Plan inválido: #{code}" unless Store::PLAN_CODES.include?(code)

      attrs = {
        plan_code: code,
        plan_status: "active",
        trial_ends_at: nil,
        plan_expires_at: code == "barrio" ? nil : duration.from_now
      }
      store.update!(attrs)
      store
    end

    def self.activate_from_reference!(external_reference, duration: 30.days)
      match = REFERENCE_PATTERN.match(external_reference.to_s)
      return nil unless match

      store = Store.find_by(id: match[1].to_i)
      plan_code = match[2]
      return nil unless store && Store::PLAN_CODES.include?(plan_code)

      activate!(store: store, plan_code: plan_code, duration: duration)
    end
  end
end
