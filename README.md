# Fidecard Pagos

**Fidecard Pagos** is a Spanish-localized electronic payment terminal (POS) web application built with **Ruby on Rails 8.1** and **Ruby 4.0**. It allows authenticated merchants (*comercios*) to manage registered payment cards, validate cardholder details on the fly, process credit/debit card transactions via **ActiveMerchant**, and display LCD-style transaction receipts.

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
    USERS {
        integer id PK
        string username
        string email
        string password_hash
        string password_salt
        string comercio
        string nombre
        datetime created_at
        datetime updated_at
    }

    CARDS {
        integer id PK
        string card_number "limit 8"
        string first_name
        string last_name
        date card_expires_on
        datetime created_at
        datetime updated_at
    }

    ORDERS {
        integer id PK
        integer amount
        string ip_address
        string first_name
        string last_name
        string card_type
        date card_expires_on
        integer finana "installments 1..36"
        string description
        datetime created_at
        datetime updated_at
    }

    ORDER_TRANSACTIONS {
        integer id PK
        integer order_id FK
        string action
        integer amount "in cents"
        boolean success
        string authorization
        string message
        text params "YAML serialized hash"
        datetime created_at
        datetime updated_at
    }

    ORDERS ||--o{ ORDER_TRANSACTIONS : "has_many :transactions"
```

---

## Key Features

- **Merchant Authentication:** Sign up, login (via username or email), profile editing, and session-based access control backed by `BCrypt` password hashing.
- **Card Registry (CRUD):** Manage registered cards (`card_number`, cardholder name, and expiration date) via HTML views or JSON endpoints.
- **One-Click Card Lookup:** Entering a card number on the payment terminal and pressing **Validar** auto-populates the cardholder's name and expiration date from the `cards` table.
- **Mercado Pago Dynamic QR (Interoperable) & Card Payment Brick:** Generate on-screen EMVCo QR codes compatible with Mercado Pago, MODO, Ualá, and bank apps (via Orders API `/v1/orders`), or accept tokenized cards via Mercado Pago Card Payment Brick (`/v1/payments`) with HMAC-SHA256 verified webhooks.
- **Offline Mocking Infrastructure (`MERCADO_PAGO_MOCK=true`):** Develop, demo, and test all QR and card flows with zero network calls and zero transaction fees (built-in QR payment simulator & deterministic mock card tokens).
- **Electronic Payment Processing (Legacy):** Preserves existing ActiveMerchant support (`PortaCash`, `Visa`, `MasterCard`, `Discover`, `American Express`) and `Validar` card registry lookup.
- **Transaction Audit Log & LCD Receipts:** Every purchase attempt records an `OrderTransaction` with authorization code, status message, and serialized gateway response parameters, rendered in a dot-matrix LCD receipt view.
- **Production-Ready Container Deployment:** Multi-stage `Dockerfile`, `Thruster`, `Docker Compose`, and `Kamal` configurations with automatic `db:prepare` and persistent SQLite volume mounting.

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
| [Domain & Data Model](docs/domain-and-data-model.md) | Detailed schema, Active Record models, validations, virtual attributes, and migrations |
| [Payment Workflow](docs/payment-workflow.md) | End-to-end POS transaction flows (Mercado Pago QR, Card Brick, Mock & ActiveMerchant) |
| [Mercado Pago Setup & Mocking](docs/mercado-pago-setup.md) | Account requirements, Store/POS setup, webhooks, and zero-cost offline mock infrastructure |
| [Authentication & Security](docs/authentication-and-security.md) | Session management, BCrypt hashing, Strong Parameters, CSRF/CSP, and log filtering |
| [Routes & Controllers](docs/routes-and-controllers.md) | Complete HTTP endpoint reference, request parameters, and controller behaviors |
| [Development & Testing](docs/development-and-testing.md) | Local setup, environment variables, fixtures, `BogusGateway`, and testing conventions |
| [Docker Deployment Guide](DEPLOYMENT.md) | Production deployment via Docker Compose, Docker CLI, and Kamal |
