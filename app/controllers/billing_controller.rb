class BillingController < ApplicationController
  before_action :login_required

  def show
    @store = current_store
    @entitlements = @store.entitlements
    @plans = Billing::PlanCatalog.all

    wa_number = ENV["SALES_WHATSAPP_NUMBER"].to_s.gsub(/\D/, "")
    wa_text = ERB::Util.url_encode("Hola! Soy #{@store.name} (slug: #{@store.slug}) y quiero activar o consultar por mi plan en Fidecard Pagos.")
    @whatsapp_url = wa_number.present? ? "https://wa.me/#{wa_number}?text=#{wa_text}" : "https://wa.me/?text=#{wa_text}"
  end
end
