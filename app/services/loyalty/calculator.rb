module Loyalty
  # Server-side loyalty & accelerator calculator.
  # Policies:
  # - Best single accelerator wins (margin-safe: picks highest-value discount rule and highest-yield points rule).
  # - Points are earned on the net amount actually paid after discounts & point redemptions.
  class Calculator
    Result = Struct.new(
      :subtotal,
      :rule_discount,
      :redeem_discount,
      :total_discount,
      :net_amount,
      :points_redeemed,
      :points_earned,
      :applied_discount_rule,
      :applied_points_rule,
      :applied_rules,
      keyword_init: true
    )

    def initialize(store:, customer:, subtotal:, quantity:, payment_provider:, points_to_redeem: 0, at: Time.current)
      @store = store
      @customer = customer
      @subtotal = subtotal.to_d.round(2)
      @quantity = quantity.to_i
      @payment_provider = payment_provider.to_s
      @points_to_redeem = points_to_redeem.to_i
      @at = at
    end

    def call
      return zero_result unless @store&.loyalty_enabled? && @customer.present? && @subtotal > 0

      matched = @store.loyalty_rules.active.ordered.select do |rule|
        rule.matches?(
          subtotal: @subtotal,
          quantity: @quantity,
          payment_provider: @payment_provider,
          customer: @customer,
          at: @at
        )
      end

      # 1. Best single discount accelerator wins
      best_discount_rule, rule_discount = pick_best_discount(matched.select(&:discount_rule?))

      # 2. Enforce store max discount cap (margin protection)
      max_total_discount = (@subtotal * (@store.loyalty_max_discount_pct.to_d / 100)).round(2)
      rule_discount = [ rule_discount, max_total_discount ].min
      remaining_discount_room = [ max_total_discount - rule_discount, 0.to_d ].max

      # 3. Point redemption (clamped to customer balance and remaining discount cap)
      point_value = @store.loyalty_point_value.to_d
      max_points_by_cap = point_value > 0 ? (remaining_discount_room / point_value).floor : 0
      points_redeemed = [ [ @points_to_redeem, 0 ].max, @customer.points_balance, max_points_by_cap ].min
      redeem_discount = (points_redeemed * point_value).round(2)

      total_discount = (rule_discount + redeem_discount).round(2)
      net_amount = [ (@subtotal - total_discount).round(2), 0.to_d ].max

      # 4. Earn points strictly on net_amount actually paid; best single points accelerator wins
      base_unit = @store.loyalty_currency_unit.to_d
      base_points = base_unit > 0 ? (net_amount / base_unit).floor : 0
      best_points_rule, points_earned = pick_best_points(matched.select(&:points_rule?), base_points)

      applied_rules = [ best_discount_rule, best_points_rule ].compact.map do |rule|
        { "id" => rule.id, "name" => rule.name, "reward" => rule.reward_label }
      end

      Result.new(
        subtotal: @subtotal,
        rule_discount: rule_discount,
        redeem_discount: redeem_discount,
        total_discount: total_discount,
        net_amount: net_amount,
        points_redeemed: points_redeemed,
        points_earned: points_earned,
        applied_discount_rule: best_discount_rule,
        applied_points_rule: best_points_rule,
        applied_rules: applied_rules
      )
    end

    private

    def pick_best_discount(discount_rules)
      best_rule = nil
      best_amount = 0.to_d

      discount_rules.each do |rule|
        amount =
          if rule.reward_type == "percent_discount"
            (@subtotal * (rule.reward_value.to_d / 100)).round(2)
          else
            [ rule.reward_value.to_d, @subtotal ].min.round(2)
          end

        if amount > best_amount
          best_amount = amount
          best_rule = rule
        end
      end

      [ best_rule, best_amount ]
    end

    def pick_best_points(points_rules, base_points)
      return [ nil, base_points ] if points_rules.empty?

      best_rule = nil
      best_points = base_points

      points_rules.each do |rule|
        candidate =
          if rule.reward_type == "points_multiplier"
            (base_points * rule.reward_value.to_d).floor
          else
            base_points + rule.reward_value.to_i
          end

        if candidate > best_points
          best_points = candidate
          best_rule = rule
        end
      end

      [ best_rule, best_points ]
    end

    def zero_result
      Result.new(
        subtotal: @subtotal,
        rule_discount: 0.to_d,
        redeem_discount: 0.to_d,
        total_discount: 0.to_d,
        net_amount: @subtotal,
        points_redeemed: 0,
        points_earned: 0,
        applied_discount_rule: nil,
        applied_points_rule: nil,
        applied_rules: []
      )
    end
  end
end
