require "net/http"
require "json"

namespace :mercado_pago do
  desc "Create a Store (Sucursal) and POS (Caja) in Mercado Pago for Dynamic QR payments"
  task setup_pos: :environment do
    token = ENV["MERCADO_PAGO_ACCESS_TOKEN"].to_s.strip
    abort "ERROR: Set MERCADO_PAGO_ACCESS_TOKEN first (e.g. from your Mercado Pago test/prod seller account)." if token.empty?

    store_name = ENV.fetch("STORE_NAME", "Sucursal Fidecard Pagos")
    external_store_id = ENV.fetch("EXTERNAL_STORE_ID", "SUC001")
    pos_name = ENV.fetch("POS_NAME", "Caja 1 Fidecard")
    external_pos_id = ENV.fetch("EXTERNAL_POS_ID", "SUC001POS01")

    mp_request = lambda do |method, path, payload = nil|
      uri = URI.join(MercadoPagoConfig::API_BASE_URL, path)
      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = true
      req = method == :get ? Net::HTTP::Get.new(uri) : Net::HTTP::Post.new(uri)
      req["Authorization"] = "Bearer #{token}"
      req["Content-Type"] = "application/json"
      req.body = JSON.generate(payload) if payload
      res = http.request(req)
      [ res.code.to_i, res.body.present? ? JSON.parse(res.body) : {} ]
    end

    code, me = mp_request.call(:get, "/users/me")
    abort "ERROR fetching /users/me (HTTP #{code}): #{me}" unless code == 200
    user_id = me["id"]
    puts "Authenticated Mercado Pago seller user_id=#{user_id} (#{me['nickname']})"

    store_payload = {
      name: store_name,
      external_id: external_store_id,
      location: {
        street_number: ENV.fetch("STORE_STREET_NUMBER", "100"),
        street_name: ENV.fetch("STORE_STREET_NAME", "Av. Corrientes"),
        city_name: ENV.fetch("STORE_CITY", "Palermo"),
        state_name: ENV.fetch("STORE_STATE", "Capital Federal"),
        latitude: ENV.fetch("STORE_LAT", "-34.603722").to_f,
        longitude: ENV.fetch("STORE_LNG", "-58.381592").to_f
      }
    }
    code, store = mp_request.call(:post, "/users/#{user_id}/stores", store_payload)
    abort "ERROR creating Store (HTTP #{code}): #{store}" unless code.between?(200, 299)
    puts "Created Store id=#{store['id']} external_id=#{store['external_id']}"

    pos_payload = {
      name: pos_name,
      fixed_amount: true,
      store_id: store["id"],
      external_store_id: external_store_id,
      external_id: external_pos_id
    }
    code, pos = mp_request.call(:post, "/pos", pos_payload)
    abort "ERROR creating POS (HTTP #{code}): #{pos}" unless code.between?(200, 299)

    puts "Created POS id=#{pos['id']} external_id=#{pos['external_id']}"
    puts "\nAdd this to your .env file:"
    puts "MERCADO_PAGO_POS_ID=#{pos['external_id']}"
  end
end
