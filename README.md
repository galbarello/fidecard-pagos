# Fidecard Pagos

**Fidecard Pagos** is a Spanish-localized, multi-tenant mobile store POS, inventory, and electronic payment terminal web application built with **Ruby on Rails 8.1** and **Ruby 4.0**. A merchant (*comercio*) in Argentina can run an entire shop from a cellphone: capture product photos and EAN barcodes with the camera, ring up carts in **Caja** (**Cash** with live *vuelto*, **Mercado Pago Interoperable QR** for MODO/Ualá/MP/Banks, **Transferencia** via Alias/CVU with WhatsApp share, **Mercado Pago Card Brick**, or **Apple / Google Pay** checkout link), track atomic stock movements, review the **Daily Register (`/sales`)**, and display LCD-style transaction receipts — with zero raw card storage.

---

## System Architecture

```mermaid
flowchart LR
    Client["Mobile / Tablet / POS Browser (PWA · Hotwire · Tailwind CSS)"]
    Thruster["Thruster HTTP/2 Proxy (Port 80 · Asset Cache)"]
    Puma["Puma Application Server (Port 3000 · Rails 8.1)"]
    Auth["ControllerAuthentication (BCrypt + Cookie Session)"]
    Propshaft["Propshaft + Tailwind CSS + Importmap (Turbo · Stimulus · LCD Fonts)"]
    DB[("SQLite 3 Database (storage/production.sqlite3)")]
    Gateway["Payment Gateways (Mercado Pago QR/Card · Offline Mock · ActiveMerchant)"]

    Client -->|HTTPS / HTTP| Thruster
    Thruster --> Puma
    Puma --> Auth
    Puma --> Propshaft
    Puma -->|Active Record| DB
    Puma -->|Purchase Request| Gateway
    Gateway -->|Auth Code & Params| Puma
```

---

## Core Payment Workflow

```mermaid
sequenceDiagram
    actor Merchant
    participant Browser as Mobile POS UI
    participant Orders as OrdersController
    participant Cards as Card Registry (SQLite)
    participant Order as Order Model
    participant GW as ActiveMerchant Gateway

    Merchant->>Browser: Open "/" (Pago Electrónico)
    Browser->>Orders: GET /orders/new
    Orders-->>Browser: Render payment form (requires login)

    opt Pre-fill cardholder details
        Merchant->>Browser: Enter card number & click "Validar"
        Browser->>Orders: POST /orders (commit=Validar)
        Orders->>Cards: Card.find_by(card_number)
        Cards-->>Orders: first_name, last_name, card_expires_on
        Orders-->>Browser: Re-render form with populated fields
    end

    Merchant->>Browser: Enter amount, installments, PIN & click "Procesar"
    Browser->>Orders: POST /orders
    Orders->>Order: Save order (validated)
    Order->>GW: purchase(amount_in_cents, credit_card, options)
    GW-->>Order: Response (success?, authorization, message, params)
    Order->>Cards: Persist OrderTransaction audit record
    alt Approved
        Orders-->>Browser: Render orders/success (LCD receipt)
    else Declined / Error
        Orders-->>Browser: Render orders/failure (LCD error slip)
    end
```

---

## Data Model

```mermaid
erDiagram
    STORES {
        integer id PK
        string name
        string slug
        string currency
        string transfer_alias
        string transfer_cvu
    }

    USERS {
        integer id PK
        integer store_id FK
        string username
        string email
        string comercio
        string nombre
        string role
    }

    PRODUCTS {
        integer id PK
        integer store_id FK
        string ean
        string name
        decimal price
        integer stock_quantity
        integer min_stock_threshold
        boolean active
    }

    ORDERS {
        integer id PK
        integer store_id FK
        integer user_id FK
        string payment_provider
        string status
        decimal amount
        decimal cash_received
        decimal cash_change
        datetime stock_deducted_at
        string public_token
        datetime expires_at
        string external_reference
    }

    ORDER_ITEMS {
        integer id PK
        integer order_id FK
        integer product_id FK
        string product_name
        string ean
        decimal unit_price
        integer quantity
        decimal subtotal
    }

    STOCK_MOVEMENTS {
        integer id PK
        integer store_id FK
        integer product_id FK
        integer order_id FK
        integer user_id FK
        string movement_type
        integer delta
        integer stock_after
        string note
    }

    ORDER_TRANSACTIONS {
        integer id PK
        integer order_id FK
        string action
        string provider
        string status
        integer amount
        boolean success
        string authorization
    }

    STORES ||--o{ USERS : "has_many"
    STORES ||--o{ PRODUCTS : "has_many"
    STORES ||--o{ ORDERS : "has_many"
    STORES ||--o{ STOCK_MOVEMENTS : "has_many"
    ORDERS ||--o{ ORDER_ITEMS : "has_many"
    ORDERS ||--o{ ORDER_TRANSACTIONS : "has_many :transactions"
    ORDERS ||--o{ STOCK_MOVEMENTS : "has_many"
    PRODUCTS ||--o{ ORDER_ITEMS : "has_many"
    PRODUCTS ||--o{ STOCK_MOVEMENTS : "has_many"
```

---

## Key Features

- **Multi-Tenant Store Isolation (`Store` & `StoreScoped`):** Every merchant account belongs to a `Store`, isolating products, stock movements, and orders via `current_store`.
- **Camera Product Catalog (`/products`):** Add and edit store products on a phone with rear-camera photo capture (client-side compression + Active Storage) and live EAN barcode scanning (`BarcodeDetector` on Android Chrome + `@zxing/browser` fallback on iOS Safari), with mobile-friendly pagination.
- **Mobile Cashier (`/cashier`):** Scan EAN barcodes or tap product tiles into a live cart (built with safe DOM APIs), see low/zero-stock warnings without blocking sales, and charge via **Efectivo** (*vuelto* calculator), **QR Interoperable**, **Transferencia (Alias / CVU)**, or **Apple / Google Pay** checkout link.
- **Bank & Wallet Transferencias (`transfer`):** Configure your store's Alias, CVU/CBU, and account holder name in **Perfil** (`/user/edit`), share payment details via one-tap copy or **WhatsApp**, and confirm accreditation to issue the LCD receipt and deduct stock once.
- **Mercado Pago Dynamic QR (Interoperable) & Card Payment Brick:** Generate BCRA Transferencias 3.0 EMVCo QR codes compatible with Mercado Pago, MODO, Ualá, Personal Pay, Naranja X, and bank apps (via Orders API `/v1/orders`), or accept tokenized cards via Mercado Pago Card Payment Brick (`/v1/payments`) with HMAC-SHA256 verified webhooks. Zero raw card storage.
- **Apple Pay & Google Pay Checkout Link (`/pay/:token`):** Generate a customer-scanned QR and WhatsApp payment link with offline mock simulator (live Stripe integration tracked in [RFC-001](docs/rfcs/001-international-apple-google-pay-stripe.md) for international expansion).
- **Customer Fidelization, Accelerators & Digital Loyalty Card (`/customers`, `/loyalty`, `/fidelidad/:code`):** Register frequent shoppers (Name + WhatsApp + Social Network Registry for Instagram/Facebook/TikTok), configure margin-safe accelerators by **quantity**, **days of week**, **payment method**, or **visit recurrence** (best single accelerator wins; points earned on net amount paid), redeem/earn points atomically in `/cashier`, and share each shopper's scannable digital loyalty card via **WhatsApp**.
- **Factura Digital (ARCA / ex-AFIP) & Monotributo Limit Alerts (`/fiscal`, `/invoices`, `/factura/:token`):** Configure store CUIT (Modulo-11 validated), Monotributo category (`A`–`K`), and Punto de Venta; monitor rolling 12-month invoiced revenue with sensible preventive/critical/exclusion-risk alerts; emit 1-tap **Factura C** from `/orders/:id` and **Nota de Crédito C** from `/invoices/:id` (offline ARCA mock with sequential numbering, 14-digit CAE, official RG 4892/2020 QR, printable view, and WhatsApp share; live WSAA/WSFEv1 tracked in [RFC-003](docs/rfcs/003-live-arca-wsaa-wsfe-invoicing.md)).
- **Atomic Stock Ledger (`/stock`):** Idempotent stock deduction upon order approval (`Order#deduct_stock_once!`), manual restock/adjustment by product or EAN, low-stock alerts, and full `StockMovement` audit history.
- **Daily Register (`/sales`):** Date-filterable summary of daily approved revenue, compact Monotributo 12-month status gauge, order count, units sold, payment-method breakdown (`Efectivo`, `Transferencia`, `QR Interoperable`, `Tarjeta MP`, `Apple Pay`, `Google Pay`), `FC`/`NC` invoice badges, and direct links to itemized LCD receipts.
- **Mobile-First PWA Navigation:** Thumb-friendly fixed bottom tab bar (`Caja`, `Productos`, `Stock`, `Ventas`, `Cobrar`) on phones with `safe-bottom` support and desktop top navigation on wider screens.
- **Offline Mocking Infrastructure (`MERCADO_PAGO_MOCK=true`):** Develop, demo, and test all QR, Card Brick, and Wallet flows with zero network calls and zero transaction fees.
- **Production-Ready Container Deployment, Backups & Local CI:** Multi-stage `Dockerfile`, `Thruster`, `Docker Compose`, `Kamal`, `bin/backup-db` online SQLite backups, Rails 8 `rate_limit`, and local `bin/ci` (Zeitwerk + RuboCop + Bundler-Audit + Brakeman + Minitest + Playwright E2E across iPhone 15 WebKit, Android Pixel 7, and Desktop Chrome).

---

## Tech Stack

| Layer | Technology |
| --- | --- |
| Language & Runtime | Ruby `4.0.6` |
| Web Framework | Ruby on Rails `8.1.4.1` |
| Database | SQLite 3 (`sqlite3` gem) |
| Payment Gateways | Mercado Pago (`mercadopago-sdk` + Orders QR API + `rqrcode`), Offline Mock Gateway, ActiveMerchant |
| Password Hashing | BCrypt (`bcrypt`) |
| Asset Pipeline | Propshaft (`1.3.2`) + Tailwind CSS (`tailwindcss-rails`) + Importmap |
| Application Server | Puma (`8.2`) + Thruster (`0.1`) |
| UI & Device Support | ERB, Hotwire (Turbo + Stimulus), Installable PWA, LCD Dot-Matrix Fonts |
| Testing | Minitest + Mocha (`ActionDispatch::IntegrationTest`) |
| Deployment | Docker, Docker Compose, Kamal |

---

## Quick Start

### Local Development

```bash
# 1. Install dependencies (requires Ruby 4.0.6)
bundle install

# 2. Create and migrate the SQLite database
bin/rails db:prepare

# 3. Start the development server + Tailwind watcher
bin/dev
```

Open `http://localhost:3000`. Unauthenticated requests redirect to `/login`; create a merchant account at `/signup`.

### Run Local CI & Test Suites

```bash
# Run full local CI (Zeitwerk + Minitest + Playwright on iPhone, Android & Desktop)
bin/ci

# Unit & HTTP integration tests only (Minitest, offline)
bin/rails test

# End-to-end browser tests only (iPhone 15 WebKit, Android Pixel 7, Desktop Chrome)
bin/e2e
```

### Run with Docker Compose

```bash
cp .env.example .env
# Set SECRET_KEY_BASE in .env (generate via `bin/rails secret`)
docker compose up -d --build
curl http://localhost:3000/up
```

---

## Documentation

Detailed guides covering every aspect of the application live in [`docs/`](docs/):

| Document | Description |
| --- | --- |
| [Architecture Overview](docs/architecture.md) | System layers, request lifecycle, Propshaft assets, Spanish I18n, and directory layout |
| [Wardley Strategy Map](docs/strategy-wardley-map.md) | PMF-first product roadmap mapping Live ARCA, Coops, Dynamic Pricing, Agentic Shopping & deferred RFCs |
| [Design System & Brand Guide](docs/design-system.md) | New Fidecard logo, Obsidian & Cobalt color tokens, self-hosted fonts, and `.fc-*` UI primitives |
| [Domain & Data Model](docs/domain-and-data-model.md) | Detailed schema, Active Record models, validations, virtual attributes, and migrations |
| [Payment Workflow](docs/payment-workflow.md) | End-to-end POS transaction flows (Mercado Pago QR, Card Brick, Mock & ActiveMerchant) |
| [Mercado Pago Setup & Mocking](docs/mercado-pago-setup.md) | Account requirements, Store/POS setup, webhooks, and zero-cost offline mock infrastructure |
| [Authentication & Security](docs/authentication-and-security.md) | Session management, BCrypt hashing, Strong Parameters, CSRF/CSP, and log filtering |
| [Routes & Controllers](docs/routes-and-controllers.md) | Complete HTTP endpoint reference, request parameters, and controller behaviors |
| [Development & Testing](docs/development-and-testing.md) | Local setup, environment variables, fixtures, and testing conventions |
| [Docker Deployment Guide](DEPLOYMENT.md) | Production deployment via Docker Compose, Docker CLI, and Kamal |
| [RFC-001: International Apple/Google Pay (Stripe)](docs/rfcs/001-international-apple-google-pay-stripe.md) | Deferred next-phase RFC for international expansion via Stripe Express Checkout |
| [RFC-002: Post-PMF Tech Stack & Scaling Upgrades](docs/rfcs/002-post-pmf-tech-stack-and-scaling-upgrades.md) | Deferred post-PMF RFC: keep Rails 8.1 and scale via Solid Cable, Solid Queue, PostgreSQL/Litestream, and Hotwire Native |
| [RFC-003: Live ARCA WSAA + WSFEv1 Invoicing](docs/rfcs/003-live-arca-wsaa-wsfe-invoicing.md) | Implemented live ARCA X.509/SOAP electronic invoicing (`FiscalIssuer`, CSR generator, `WsaaClient`, `WsfeClient`) |
| [RFC-004: Domain Objects & CQRS-Lite Scaling Plan](docs/rfcs/004-domain-objects-cqrs-lite-scaling-plan.md) | 5-phase migration from vanilla Rails callbacks to explicit Commands, SQL Query Objects & `Solid*` stack at \$0 extra ops spend |
