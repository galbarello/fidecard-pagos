module Public
  class CheckoutsController < ApplicationController
    layout "public_checkout"

    rate_limit to: 30, within: 3.minutes, only: :confirm,
               unless: -> { MercadoPagoConfig.mock_mode? },
               with: -> { head :too_many_requests }

    before_action :set_order

    def show
    end

    def confirm
      unless @order.wallet_active?
        return redirect_to public_checkout_path(@order.public_token),
                           alert: "Este enlace de pago ya no está disponible."
      end

      unless MercadoPagoConfig.mock_mode?
        return redirect_to public_checkout_path(@order.public_token),
                           alert: "Falta configurar el procesador de pagos en vivo (Stripe)."
      end

      result = Payments::ExpressWalletGateway.new.confirm_mock(
        @order,
        wallet_type: params[:wallet_type],
        outcome: params[:outcome].presence || "approved"
      )
      Orders::ApplyPaymentResult.call(@order, result: result, action: "wallet_confirm")

      redirect_to public_checkout_path(@order.public_token)
    end

    private

    def set_order
      @order = Order.includes(:store, :order_items).find_by!(public_token: params[:token])
    end
  end
end
