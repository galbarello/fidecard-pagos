class DemoController < ApplicationController
  before_action :ensure_demo_enabled
  before_action :login_required, only: [ :show, :reset ]

  rate_limit to: 30, within: 1.minute, only: [ :start, :reset ], with: -> {
    redirect_to login_path, alert: "Demasiados intentos en modo demo. Esperá un momento."
  }

  def show
    @store = current_store
    @sample_customer = current_store.customers.order(:id).first
    @unfactured_order = current_store.orders.where(status: "approved").includes(:invoices).order(created_at: :desc).find { |o| o.authorized_factura.nil? }
    @sample_invoice = current_store.invoices.facturas.authorized.recent.first
    @monitor = Fiscal::MonotributoMonitor.new(issuer: current_store.primary_fiscal_issuer).call
  end

  def start
    user = Demo::StoreSeeder.seed!(reset: false)
    reset_session
    session[:user_id] = user.id
    redirect_to demo_path, notice: "Modo Demo activo · Bienvenido a #{user.comercio}."
  end

  def reset
    unless Demo::StoreSeeder.demo_store?(current_store)
      return redirect_to root_path, alert: "El reinicio de demo solo está disponible en la cuenta Demo."
    end

    Demo::StoreSeeder.seed!(reset: true)
    redirect_to demo_path, notice: "Datos de la Demo reiniciados al estado inicial."
  end

  private

  def ensure_demo_enabled
    return if Demo::StoreSeeder.enabled?

    head :not_found
  end
end
