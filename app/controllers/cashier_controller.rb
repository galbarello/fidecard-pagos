class CashierController < ApplicationController
  before_action :login_required

  def show
    @products = current_store.products.active.with_attached_photo.order(:name)
  end

  def loyalty_preview
    unless current_entitlements.allows?(:loyalty_program)
      subtotal = params[:subtotal].to_d.to_f.round(2)
      return render json: {
        subtotal: subtotal,
        rule_discount: 0.0,
        redeem_discount: 0.0,
        total_discount: 0.0,
        net_amount: subtotal,
        points_redeemed: 0,
        points_earned: 0,
        applied_rules: [],
        locked: true
      }
    end

    customer = current_store.customers.find_by(id: params[:customer_id])
    result = Loyalty::Calculator.new(
      store: current_store,
      customer: customer,
      subtotal: params[:subtotal].to_d,
      quantity: params[:quantity].to_i,
      payment_provider: params[:payment_provider].to_s,
      points_to_redeem: params[:points_to_redeem].to_i
    ).call

    render json: {
      subtotal: result.subtotal.to_f.round(2),
      rule_discount: result.rule_discount.to_f.round(2),
      redeem_discount: result.redeem_discount.to_f.round(2),
      total_discount: result.total_discount.to_f.round(2),
      net_amount: result.net_amount.to_f.round(2),
      points_redeemed: result.points_redeemed,
      points_earned: result.points_earned,
      applied_rules: result.applied_rules
    }
  end
end
