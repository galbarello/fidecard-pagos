class CardsController < ApplicationController
  before_action :login_required

  # GET /cards
  # GET /cards.json
  def index
    @cards = current_store.cards.order(created_at: :desc)

    respond_to do |format|
      format.html
      format.json { render json: @cards }
    end
  end

  # GET /cards/1
  # GET /cards/1.json
  def show
    @card = current_store.cards.find(params[:id])

    respond_to do |format|
      format.html
      format.json { render json: @card }
    end
  end

  # GET /cards/new
  # GET /cards/new.json
  def new
    @card = current_store.cards.new

    respond_to do |format|
      format.html
      format.json { render json: @card }
    end
  end

  # GET /cards/1/edit
  def edit
    @card = current_store.cards.find(params[:id])
  end

  # POST /cards
  # POST /cards.json
  def create
    @card = current_store.cards.new(card_params)

    respond_to do |format|
      if @card.save
        format.html { redirect_to @card, notice: "Card was successfully created." }
        format.json { render json: @card, status: :created, location: @card }
      else
        format.html { render :new, status: :unprocessable_content }
        format.json { render json: @card.errors, status: :unprocessable_content }
      end
    end
  end

  # PATCH/PUT /cards/1
  # PATCH/PUT /cards/1.json
  def update
    @card = current_store.cards.find(params[:id])

    respond_to do |format|
      if @card.update(card_params)
        format.html { redirect_to @card, notice: "Card was successfully updated." }
        format.json { head :ok }
      else
        format.html { render :edit, status: :unprocessable_content }
        format.json { render json: @card.errors, status: :unprocessable_content }
      end
    end
  end

  # DELETE /cards/1
  # DELETE /cards/1.json
  def destroy
    @card = current_store.cards.find(params[:id])
    @card.destroy

    respond_to do |format|
      format.html { redirect_to cards_url }
      format.json { head :ok }
    end
  end

  private

  def card_params
    params.fetch(:card, {}).permit(:card_number, :first_name, :last_name, :card_expires_on)
  end
end
