require "yaml"

module Billing
  class PlanCatalog
    def self.plans
      @plans ||= YAML.load_file(Rails.root.join("config/plans.yml")).fetch("plans")
    end

    def self.codes
      plans.keys
    end

    def self.find(code)
      plans[code.to_s] || plans.fetch("barrio")
    end

    def self.all
      plans.map { |code, attrs| attrs.merge("code" => code) }
    end
  end
end
