module Demo
  # Seeds and resets a realistic, isolated Argentine showcase store ("Almacén & Café Palermo")
  # so merchants can explore every Fidecard Pagos feature in 1 click without touching real tenants.
  class StoreSeeder
    DEMO_STORE_SLUG = "demo-palermo".freeze
    DEMO_USER_EMAIL = "demo@fidecard.ar".freeze
    DEMO_USERNAME   = "demo".freeze
    DEMO_PASSWORD   = "demo1234".freeze

    STORE_ATTRIBUTES = {
      name: "Almacén & Café Palermo",
      currency: "ARS",
      locale: "es",
      transfer_alias: "palermo.fidecard.mp",
      transfer_cvu: "0000003100012345678901",
      transfer_holder_name: "Almacén & Café Palermo",
      loyalty_enabled: true,
      loyalty_currency_unit: 100,
      loyalty_point_value: 2.0,
      loyalty_max_discount_pct: 30,
      cuit: "20-30123456-3",
      tax_condition: "monotributo",
      monotributo_category: "A",
      fiscal_activity_type: "goods",
      punto_de_venta: 2,
      prior_12m_external_revenue: 6_500_000.00,
      monotributo_warn_pct: 80,
      monotributo_critical_pct: 95,
      arca_environment: "mock",
      plan_code: "cooperativa",
      plan_status: "active",
      trial_ends_at: nil
    }.freeze

    def self.enabled?
      ENV.fetch("DEMO_MODE", "true") == "true"
    end

    def self.demo_store?(store)
      store.present? && store.slug == DEMO_STORE_SLUG
    end

    def self.seed!(reset: false)
      new.seed!(reset: reset)
    end

    def seed!(reset: false)
      ActiveRecord::Base.transaction do
        store = find_or_create_store!
        user  = find_or_create_user!(store)

        if reset || store.products.none? || store.orders.where(created_at: Time.zone.today.all_day).count < 2
          clear_store_data!(store)
          store.update!(STORE_ATTRIBUTES)
          populate_showcase_data!(store, user)
        end

        user
      end
    end

    private

    def today_timestamp(offset)
      [ Time.zone.today.beginning_of_day + 1.minute, Time.current - offset ].max
    end

    def find_or_create_store!
      store = Store.find_by(slug: DEMO_STORE_SLUG)
      return store if store

      Store.create!(STORE_ATTRIBUTES.merge(slug: DEMO_STORE_SLUG))
    end

    def find_or_create_user!(store)
      user = User.find_by(email: DEMO_USER_EMAIL) || User.find_by(username: DEMO_USERNAME)
      if user
        user.update!(store: store, comercio: store.name, nombre: "Camila (Demo)")
        user
      else
        User.create!(
          store: store,
          username: DEMO_USERNAME,
          email: DEMO_USER_EMAIL,
          nombre: "Camila (Demo)",
          comercio: store.name,
          password: DEMO_PASSWORD,
          password_confirmation: DEMO_PASSWORD
        )
      end
    end

    def clear_store_data!(store)
      store.invoices.delete_all
      Fiscal::Rolling12mRevenueQuery.invalidate!(store_id: store.id, issuer_id: store.primary_fiscal_issuer.id)
      store.loyalty_transactions.delete_all
      store.stock_movements.delete_all
      store.orders.destroy_all
      store.loyalty_rules.delete_all
      store.customers.delete_all
      store.products.destroy_all
    end

    def populate_showcase_data!(store, user)
      products = seed_products!(store)
      seed_loyalty_rules!(store)
      customers = seed_customers!(store)
      seed_orders_and_invoices!(store, user, products, customers)
    end

    def seed_products!(store)
      specs = [
        { name: "Yerba Mate Orgánica 500g", ean: "7790070412345", category: "Infusiones", price: 4800.00, stock_quantity: 18, min_stock_threshold: 5 },
        { name: "Café de Especialidad 250g", ean: "7791234567890", category: "Cafetería", price: 9500.00, stock_quantity: 12, min_stock_threshold: 4 },
        { name: "Alfajor Artesanal Chocolate", ean: "7792222333344", category: "Pastelería", price: 2200.00, stock_quantity: 3, min_stock_threshold: 6 },
        { name: "Medialunas de Manteca x6", ean: "7793333444455", category: "Panadería", price: 3600.00, stock_quantity: 24, min_stock_threshold: 6 },
        { name: "Agua Mineral 500ml", ean: "7794444555566", category: "Bebidas", price: 1400.00, stock_quantity: 36, min_stock_threshold: 10 },
        { name: "Dulce de Leche Colonial 400g", ean: "7795555666677", category: "Almacén", price: 5200.00, stock_quantity: 2, min_stock_threshold: 5 },
        { name: "Pan de Masa Madre", ean: "7796666777788", category: "Panadería", price: 4100.00, stock_quantity: 0, min_stock_threshold: 4 },
        { name: "Mermelada de Frutilla Casera", ean: "7797777888899", category: "Almacén", price: 3900.00, stock_quantity: 9, min_stock_threshold: 3 }
      ]

      specs.each_with_object({}) do |attrs, map|
        map[attrs[:name]] = store.products.create!(attrs.merge(active: true))
      end
    end

    def seed_loyalty_rules!(store)
      store.loyalty_rules.create!(
        name: "Efectivo / Transferencia 2x",
        trigger_type: "payment_provider",
        reward_type: "points_multiplier",
        reward_value: 2,
        conditions: { "providers" => %w[cash transfer] },
        active: true
      )
      store.loyalty_rules.create!(
        name: "Llevando 3+ unidades 10% OFF",
        trigger_type: "quantity",
        reward_type: "percent_discount",
        reward_value: 10,
        conditions: { "min_quantity" => 3 },
        active: true
      )
      store.loyalty_rules.create!(
        name: "Martes y Miércoles 2x",
        trigger_type: "day_of_week",
        reward_type: "points_multiplier",
        reward_value: 2,
        conditions: { "days" => [ 2, 3 ] },
        active: true
      )
      store.loyalty_rules.create!(
        name: "Premio 5ta visita (+200 pts)",
        trigger_type: "visit_milestone",
        reward_type: "bonus_points",
        reward_value: 200,
        conditions: { "every_n_visits" => 5 },
        active: true
      )
    end

    def seed_customers!(store)
      sofia = store.customers.create!(
        name: "Sofía Martínez",
        phone: "+54 9 11 5555-1201",
        email: "sofia.martinez@ejemplo.ar",
        document_number: "36451209",
        instagram_handle: "@sofimartinez.ba",
        visits_count: 4,
        last_visit_at: 2.days.ago
      )
      LoyaltyTransaction.record!(customer: sofia, transaction_type: "adjust", delta: 420, note: "Saldo inicial cliente frecuente")

      valentina = store.customers.create!(
        name: "Valentina Gómez",
        phone: "+54 9 11 5555-3402",
        email: "valen.gomez@ejemplo.ar",
        document_number: "38910442",
        instagram_handle: "@valengomez",
        tiktok_handle: "@valen.ok",
        visits_count: 7,
        last_visit_at: 1.day.ago
      )
      LoyaltyTransaction.record!(customer: valentina, transaction_type: "adjust", delta: 650, note: "Saldo acumulado compras anteriores")

      lucas = store.customers.create!(
        name: "Lucas Fernández",
        phone: "+54 9 11 5555-7788",
        instagram_handle: "@lucas.fer",
        facebook_handle: "lucas.fernandez.ba",
        visits_count: 2,
        last_visit_at: 5.days.ago
      )
      LoyaltyTransaction.record!(customer: lucas, transaction_type: "adjust", delta: 180, note: "Puntos bienvenida")

      martin = store.customers.create!(
        name: "Martín López",
        phone: "+54 9 11 5555-9090",
        visits_count: 1,
        last_visit_at: 6.days.ago
      )
      LoyaltyTransaction.record!(customer: martin, transaction_type: "adjust", delta: 90, note: "Primera compra")

      { sofia: sofia, valentina: valentina, lucas: lucas, martin: martin }
    end

    def seed_orders_and_invoices!(store, user, products, customers)
      yerba    = products.fetch("Yerba Mate Orgánica 500g")
      cafe     = products.fetch("Café de Especialidad 250g")
      alfajor  = products.fetch("Alfajor Artesanal Chocolate")
      medialun = products.fetch("Medialunas de Manteca x6")
      agua     = products.fetch("Agua Mineral 500ml")
      ddl      = products.fetch("Dulce de Leche Colonial 400g")

      # 1. Cash order with Vuelto + Factura C emitted
      order_cash = create_approved_order!(
        store: store, user: user, customer: customers[:sofia],
        provider: "cash",
        items: [ [ yerba, 1 ], [ medialun, 1 ] ],
        cash_received: 10_000.00,
        points_earned: 168,
        created_at: today_timestamp(3.hours)
      )
      Fiscal::ArcaMockGateway.new.authorize!(
        issuer: store.primary_fiscal_issuer,
        order: order_cash,
        customer: customers[:sofia],
        total_amount: order_cash.amount,
        customer_doc_type: 96,
        customer_doc_number: customers[:sofia].document_number,
        customer_name: customers[:sofia].name
      )

      # 2. Interoperable QR order + Factura C + Nota de Crédito C (demo annulment)
      order_qr = create_approved_order!(
        store: store, user: user, customer: customers[:lucas],
        provider: "mercado_pago_qr",
        items: [ [ cafe, 1 ], [ alfajor, 2 ] ],
        points_earned: 139,
        created_at: today_timestamp(2.hours)
      )
      fc_qr = Fiscal::ArcaMockGateway.new.authorize!(
        issuer: store.primary_fiscal_issuer,
        order: order_qr,
        customer: customers[:lucas],
        total_amount: order_qr.amount,
        customer_name: customers[:lucas].name
      )
      Fiscal::ArcaMockGateway.new.authorize!(
        issuer: store.primary_fiscal_issuer,
        order: order_qr,
        customer: customers[:lucas],
        associated_invoice: fc_qr,
        invoice_type: "nota_credito_c",
        total_amount: fc_qr.total_amount,
        customer_name: fc_qr.customer_name
      )

      # 3. Bank Transfer order (approved, ready for 1-tap "Emitir Factura C" during live pitch!)
      create_approved_order!(
        store: store, user: user, customer: customers[:valentina],
        provider: "transfer",
        items: [ [ ddl, 1 ], [ yerba, 1 ], [ agua, 2 ] ],
        discount_amount: 1280.00,
        points_earned: 230,
        created_at: today_timestamp(1.hour)
      )

      # 4. Apple Pay Express Wallet order (approved, ready for Factura C)
      create_approved_order!(
        store: store, user: user, customer: customers[:martin],
        provider: "apple_pay",
        items: [ [ cafe, 1 ] ],
        points_earned: 95,
        created_at: today_timestamp(30.minutes)
      )

      # 5. Restock movement in ledger so /stock history looks rich
      StockMovement.record!(
        product: yerba,
        user: user,
        movement_type: "restock",
        delta: 10,
        note: "Reposición proveedor semanal"
      )
    end

    def create_approved_order!(store:, user:, customer:, provider:, items:, created_at:, cash_received: nil, discount_amount: 0, points_earned: 0)
      subtotal = items.sum { |prod, qty| prod.price.to_d * qty }
      net_total = [ subtotal - discount_amount.to_d, 0.to_d ].max
      cash_change = cash_received ? [ cash_received.to_d - net_total, 0.to_d ].max : nil

      order = store.orders.create!(
        user: user,
        customer: customer,
        payment_provider: provider,
        status: "approved",
        subtotal_amount: subtotal,
        discount_amount: discount_amount,
        amount: net_total,
        cash_received: cash_received,
        cash_change: cash_change,
        points_earned: points_earned,
        loyalty_settled_at: created_at,
        stock_deducted_at: created_at,
        description: items.map { |p, q| "#{q}x #{p.name}" }.join(", "),
        created_at: created_at,
        updated_at: created_at
      )

      items.each do |prod, qty|
        order.order_items.create!(
          product: prod,
          product_name: prod.name,
          ean: prod.ean,
          unit_price: prod.price,
          quantity: qty,
          subtotal: prod.price.to_d * qty
        )
        StockMovement.create!(
          store: store,
          product: prod,
          order: order,
          user: user,
          movement_type: "sale",
          quantity_delta: -qty,
          stock_after: prod.stock_quantity,
          note: "Venta demo ##{order.id}",
          created_at: created_at,
          updated_at: created_at
        )
      end

      order.transactions.create!(
        action: "purchase",
        provider: provider,
        status: "approved",
        amount: (net_total * 100).round,
        success: true,
        authorization: "DEMO-#{order.id}",
        message: "Transacción aprobada (Demo)",
        created_at: created_at,
        updated_at: created_at
      )

      order
    end
  end
end
