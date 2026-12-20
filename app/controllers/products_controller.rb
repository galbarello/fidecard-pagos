class ProductsController < ApplicationController
  before_action :login_required

  def index
    @query = params[:q].to_s.strip
    @products = current_store.products.with_attached_photo.search(@query).order(:name)

    respond_to do |format|
      format.html
      format.json { render json: @products.map { |p| product_json(p) } }
    end
  end

  def show
    @product = current_store.products.with_attached_photo.find(params[:id])

    respond_to do |format|
      format.html
      format.json { render json: product_json(@product) }
    end
  end

  def new
    @product = current_store.products.new(ean: params[:ean].presence)
  end

  def edit
    @product = current_store.products.with_attached_photo.find(params[:id])
  end

  def create
    @product = current_store.products.new(product_params)

    respond_to do |format|
      if @product.save
        format.html { redirect_to @product, notice: "Producto creado correctamente." }
        format.json { render json: product_json(@product), status: :created, location: @product }
      else
        format.html { render :new, status: :unprocessable_content }
        format.json { render json: { errors: @product.errors.full_messages }, status: :unprocessable_content }
      end
    end
  end

  def update
    @product = current_store.products.find(params[:id])

    respond_to do |format|
      if @product.update(product_params)
        format.html { redirect_to @product, notice: "Producto actualizado correctamente." }
        format.json { render json: product_json(@product), status: :ok }
      else
        format.html { render :edit, status: :unprocessable_content }
        format.json { render json: { errors: @product.errors.full_messages }, status: :unprocessable_content }
      end
    end
  end

  def destroy
    @product = current_store.products.find(params[:id])
    @product.destroy

    respond_to do |format|
      format.html { redirect_to products_path, notice: "Producto eliminado." }
      format.json { head :ok }
    end
  end

  # GET /products/lookup?ean=7790895000997
  def lookup
    ean = params[:ean].to_s.strip
    product = ean.present? ? current_store.products.with_attached_photo.find_by(ean: ean) : nil

    if product
      render json: product_json(product)
    else
      render json: { error: "Producto no encontrado", ean: ean }, status: :not_found
    end
  end

  private

  def product_params
    params.fetch(:product, {}).permit(
      :ean, :name, :description, :price, :cost_price,
      :stock_quantity, :min_stock_threshold, :category, :active, :photo
    )
  end

  def product_json(product)
    {
      id: product.id,
      ean: product.ean,
      name: product.name,
      description: product.description,
      price: product.price.to_f.round(2),
      cost_price: product.cost_price&.to_f&.round(2),
      stock_quantity: product.stock_quantity,
      min_stock_threshold: product.min_stock_threshold,
      low_stock: product.low_stock?,
      category: product.category,
      active: product.active,
      photo_url: product.photo.attached? ? url_for(product.photo) : nil,
      url: product_path(product)
    }
  end
end
