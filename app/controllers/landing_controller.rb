class LandingController < ApplicationController
  layout "landing"

  def show
    wa_number = ENV["SALES_WHATSAPP_NUMBER"].to_s.gsub(/\D/, "")
    wa_text = ERB::Util.url_encode("Hola! Quiero conocer Fidecard Pagos para mi comercio.")
    @whatsapp_url = wa_number.present? ? "https://wa.me/#{wa_number}?text=#{wa_text}" : "https://wa.me/?text=#{wa_text}"
    @demo_enabled = Demo::StoreSeeder.enabled?
  end
end
