class OrdersController < ApplicationController
  before_action :login_required

  def new
    @order = Order.new
  end

  def create
    if params[:commit] == "Validar"
      @order = Order.new(order_params)
      @card = Card.find_by(card_number: @order.card_number)
      if @card
        @order.first_name = @card.first_name
        @order.last_name = @card.last_name
        @order.card_expires_on = @card.card_expires_on
      else
        @order.first_name = nil
        @order.last_name = nil
        @order.card_expires_on = nil
      end
      render :new
    else
      @order = Order.new(order_params)
      @order.ip_address = request.remote_ip
      if @order.save
        if @order.purchase
          render :success
        else
          render :failure
        end
      else
        render :new, status: :unprocessable_content
      end
    end
  end

  private

  def order_params
    params.fetch(:order, {}).permit(
      :card_number, :first_name, :last_name, :amount,
      :card_type, :finana, :card_verification, :card_expires_on, :description
    )
  end
end
