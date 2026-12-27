# frozen_string_literal: true

module Public
  class LoyaltyCardsController < ApplicationController
    layout "public_checkout"

    before_action :load_customer_and_store, only: %i[show manifest forget]

    def show
      @active_rules = @store.loyalty_rules.active.ordered
      @recent_transactions = @customer.loyalty_transactions.recent.limit(10)
    end

    def manifest
      card_path = public_loyalty_card_path(@customer.loyalty_code)
      payload = {
        name: "Tarjeta · #{@store.name}",
        short_name: @store.name.truncate(12),
        description: "Tarjeta de fidelidad de #{@customer.name} en #{@store.name}.",
        start_url: card_path,
        scope: card_path,
        display: "standalone",
        theme_color: "#090E1A",
        background_color: "#F4F6FA",
        icons: [
          { src: "/icon.png", type: "image/png", sizes: "512x512" },
          { src: "/icon.png", type: "image/png", sizes: "512x512", purpose: "maskable" }
        ]
      }

      render json: payload, content_type: "application/manifest+json"
    end

    def forget
      result = Privacy::ForgetCustomer.call(@customer, requested_by: "customer")
      redirect_to forgotten_public_loyalty_card_path(retained: result.retained_invoices_count), status: :see_other
    end

    def forgotten
      @retained_invoices_count = params[:retained].to_i
    end

    private

    def load_customer_and_store
      @customer = Customer.includes(:store).active.find_by!(loyalty_code: params[:code].to_s.strip.upcase)
      @store = @customer.store
    end
  end
end
