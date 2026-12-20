module Public
  class LoyaltyCardsController < ApplicationController
    layout "public_checkout"

    def show
      @customer = Customer.includes(:store).active.find_by!(loyalty_code: params[:code].to_s.strip.upcase)
      @store = @customer.store
      @active_rules = @store.loyalty_rules.active.ordered
      @recent_transactions = @customer.loyalty_transactions.recent.limit(10)
    end
  end
end
