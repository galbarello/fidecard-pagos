class FiscalController < ApplicationController
  before_action :login_required

  def index
    @store = current_store
    @monitor = Fiscal::MonotributoMonitor.new(store: @store).call
    @scales = Fiscal::MonotributoMonitor.scales
  end

  def update_settings
    if current_store.update(fiscal_settings_params)
      redirect_to fiscal_path, notice: "Configuración fiscal actualizada correctamente."
    else
      redirect_to fiscal_path, alert: current_store.errors.full_messages.to_sentence
    end
  end

  private

  def fiscal_settings_params
    params.fetch(:store, {}).permit(
      :cuit, :tax_condition, :monotributo_category, :fiscal_activity_type,
      :punto_de_venta, :prior_12m_external_revenue,
      :monotributo_warn_pct, :monotributo_critical_pct, :arca_environment
    )
  end
end
