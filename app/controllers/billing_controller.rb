# frozen_string_literal: true

class BillingController < ApplicationController
  before_action :login_required
  before_action :require_owner!

  def show
    @store = current_store
    @entitlements = current_entitlements
    @plans = Billing::PlanCatalog.all
    @pending_checkout = session[:pending_billing_checkout]
    @mock_mode = MercadoPagoConfig.mock_mode?
    wa_msg = "Hola! Quiero activar o cambiar el plan de #{@store.name} (plan actual: #{@entitlements.plan_name})."
    @whatsapp_url = "https://wa.me/?text=#{ERB::Util.url_encode(wa_msg)}"
  end

  def checkout
    result = Billing::MercadoPagoCheckout.new(
      store: current_store,
      plan_code: params[:plan_code],
      back_urls: {
        success: billing_success_url,
        failure: billing_failure_url,
        pending: billing_url
      }
    ).call

    if result.mock
      session[:pending_billing_checkout] = {
        "plan_code" => result.plan_code,
        "plan_name" => result.plan_name,
        "amount_ars" => result.amount_ars,
        "preference_id" => result.preference_id,
        "external_reference" => result.external_reference
      }
      redirect_to billing_path, notice: "[MOCK] Preferencia de Mercado Pago creada (#{result.preference_id}). Simulá el pago debajo."
    else
      redirect_to result.init_point, allow_other_host: true
    end
  rescue Billing::MercadoPagoCheckout::Error => e
    redirect_to billing_path, alert: e.message
  end

  def mock_approve
    unless MercadoPagoConfig.mock_mode?
      return redirect_to billing_path, alert: "La simulación solo está disponible en modo mock."
    end

    pending = session.delete(:pending_billing_checkout) || {}
    plan_code = params[:plan_code].presence || pending["plan_code"]
    Billing::PlanActivator.activate!(store: current_store, plan_code: plan_code)
    redirect_to billing_path, notice: "[MOCK] Pago acreditado. Tu comercio ya opera con #{current_store.reload.entitlements.plan_name}."
  rescue ArgumentError => e
    redirect_to billing_path, alert: e.message
  end

  def success
    status = (params[:status].presence || params[:collection_status].presence).to_s
    ext_ref = params[:external_reference].to_s

    if status == "approved" && ext_ref.start_with?("fidecard-plan-#{current_store.id}-")
      if Billing::PlanActivator.activate_from_reference!(ext_ref)
        session.delete(:pending_billing_checkout)
        return redirect_to billing_path, notice: "¡Pago acreditado en Mercado Pago! Tu plan #{current_store.reload.entitlements.plan_name} ya está activo."
      end
    end

    redirect_to billing_path, alert: "No pudimos confirmar la aprobación del pago todavía. Si ya pagaste, se activará en instantes vía webhook."
  end

  def failure
    session.delete(:pending_billing_checkout)
    redirect_to billing_path, alert: "El pago en Mercado Pago no se completó. Podés intentarlo nuevamente cuando quieras."
  end

  def downgrade
    Billing::PlanActivator.activate!(store: current_store, plan_code: "barrio")
    session.delete(:pending_billing_checkout)
    redirect_to billing_path, notice: "Tu comercio pasó a Plan Barrio ($0/mes)."
  end
end
