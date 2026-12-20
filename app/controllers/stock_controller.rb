class StockController < ApplicationController
  before_action :login_required

  def index
    @query = params[:q].to_s.strip
    @low_stock_products = current_store.products.low_stock.with_attached_photo.order(:stock_quantity, :name)
    scope = current_store.products.with_attached_photo.search(@query).order(:stock_quantity, :name)
    @products, @pagination = paginate(scope)
    @recent_movements = current_store.stock_movements.includes(:product, :user).recent.limit(20)
  end

  def adjust
    product = find_store_product
    unless product
      return redirect_to stock_path, alert: "Producto no encontrado en tu tienda."
    end

    movement_type = params[:movement_type].presence || "restock"
    raw_qty = params[:quantity].to_i

    if raw_qty == 0
      return redirect_to stock_path, alert: "La cantidad debe ser distinta de cero."
    end

    delta = movement_type == "restock" ? raw_qty.abs : raw_qty
    StockMovement.record!(
      product: product,
      delta: delta,
      movement_type: movement_type,
      user: current_user,
      note: params[:note].presence || (movement_type == "restock" ? "Reposición de stock" : "Ajuste manual")
    )

    redirect_to stock_path, notice: "Stock de #{product.name} actualizado (#{delta > 0 ? "+#{delta}" : delta} → #{product.reload.stock_quantity} u.)."
  rescue ActiveRecord::RecordInvalid, ArgumentError => e
    redirect_to stock_path, alert: "No se pudo actualizar el stock: #{e.message}"
  end

  private

  def find_store_product
    if params[:product_id].present?
      current_store.products.find_by(id: params[:product_id])
    elsif params[:ean].present?
      current_store.products.find_by(ean: params[:ean].to_s.strip)
    end
  end
end
