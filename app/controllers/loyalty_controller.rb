class LoyaltyController < ApplicationController
  before_action :login_required
  before_action :require_owner!, only: %i[update_settings create_rule toggle_rule destroy_rule]
  before_action -> { require_entitlement!(:loyalty_program) }, only: %i[update_settings create_rule toggle_rule destroy_rule]

  def index
    @store = current_store
    @rules = current_store.loyalty_rules.ordered
    @new_rule = current_store.loyalty_rules.new(trigger_type: "payment_provider", reward_type: "points_multiplier", reward_value: 2)
  end

  def update_settings
    if current_store.update(loyalty_settings_params)
      redirect_to loyalty_path, notice: "Configuración de fidelidad actualizada."
    else
      redirect_to loyalty_path, alert: current_store.errors.full_messages.to_sentence
    end
  end

  def create_rule
    rule = current_store.loyalty_rules.new(
      name: rule_params[:name],
      trigger_type: rule_params[:trigger_type],
      reward_type: rule_params[:reward_type],
      reward_value: rule_params[:reward_value],
      priority: rule_params[:priority].presence || 0,
      conditions: build_conditions(rule_params[:trigger_type])
    )

    if rule.save
      redirect_to loyalty_path, notice: "Acelerador \"#{rule.name}\" creado."
    else
      redirect_to loyalty_path, alert: rule.errors.full_messages.to_sentence
    end
  end

  def toggle_rule
    rule = current_store.loyalty_rules.find(params[:id])
    rule.update!(active: !rule.active?)
    redirect_to loyalty_path, notice: "Acelerador #{rule.active? ? 'activado' : 'pausado'}."
  end

  def destroy_rule
    rule = current_store.loyalty_rules.find(params[:id])
    rule.destroy
    redirect_to loyalty_path, notice: "Acelerador eliminado."
  end

  private

  def loyalty_settings_params
    params.fetch(:store, {}).permit(
      :loyalty_enabled, :loyalty_currency_unit, :loyalty_point_value, :loyalty_max_discount_pct
    )
  end

  def rule_params
    params.fetch(:loyalty_rule, {}).permit(
      :name, :trigger_type, :reward_type, :reward_value, :priority,
      :min_quantity, :min_subtotal, :every_n_visits, :within_days,
      days: [], providers: []
    )
  end

  def build_conditions(trigger_type)
    case trigger_type.to_s
    when "quantity"
      cond = {}
      cond["min_quantity"] = rule_params[:min_quantity].to_i if rule_params[:min_quantity].to_i > 0
      cond["min_subtotal"] = rule_params[:min_subtotal].to_d.to_f if rule_params[:min_subtotal].to_d > 0
      cond
    when "day_of_week"
      { "days" => Array(rule_params[:days]).reject(&:blank?).map(&:to_i).uniq.sort }
    when "payment_provider"
      { "providers" => Array(rule_params[:providers]).reject(&:blank?).uniq }
    when "visit_milestone"
      cond = {}
      cond["every_n_visits"] = rule_params[:every_n_visits].to_i if rule_params[:every_n_visits].to_i > 0
      cond["within_days"] = rule_params[:within_days].to_i if rule_params[:within_days].to_i > 0
      cond
    else
      {}
    end
  end
end
