# Seed realistic Argentine Demo Store ("Almacén & Café Palermo") when DEMO_MODE is enabled.
if Demo::StoreSeeder.enabled?
  user = Demo::StoreSeeder.seed!
  puts "Seeded Fidecard Pagos Demo Store: #{user.comercio} (#{user.email} / #{Demo::StoreSeeder::DEMO_PASSWORD})"
end
