# frozen_string_literal: true

class LandingController < ApplicationController
  layout "landing"

  def show
    wa_number = ENV["SALES_WHATSAPP_NUMBER"].to_s.gsub(/\D/, "")
    wa_text = ERB::Util.url_encode("Hola! Quiero conocer Fidecard Pagos para mi comercio.")
    @whatsapp_url = wa_number.present? ? "https://wa.me/#{wa_number}?text=#{wa_text}" : "https://wa.me/?text=#{wa_text}"
    @demo_enabled = Demo::StoreSeeder.enabled?
    @install_url = install_url
    @install_qr_svg = QrPresenter.svg(@install_url, module_size: 5)
  end

  def install
    @demo_enabled = Demo::StoreSeeder.enabled?
    @install_url = install_url
    @install_qr_svg = QrPresenter.svg(@install_url, module_size: 5)
    wa_msg = "Instalá Fidecard Pagos en tu celular (iPhone o Android) en 10 segundos: #{@install_url}"
    @share_whatsapp_url = "https://wa.me/?text=#{ERB::Util.url_encode(wa_msg)}"
  end
end
