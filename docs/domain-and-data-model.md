# Domain & Data Model

The application persists four tables in SQLite 3, managed by Active Record models inheriting from `ApplicationRecord`.

---

## Entity-Relationship Diagram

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
        integer finana
        string description
        datetime created_at
        datetime updated_at
    }

    ORDER_TRANSACTIONS {
        integer id PK
        integer order_id FK
        string action
        integer amount
        boolean success
        string authorization
        string message
        text params
        datetime created_at
        datetime updated_at
    }

    ORDERS ||--o{ ORDER_TRANSACTIONS : "has_many :transactions"
```

---

## Models Reference

### 1. `User` (`app/models/user.rb`)

Represents a merchant (*comercio*) operator authorized to log in and process payments or manage cards.

| Column | Type | Purpose |
| --- | --- | --- |
| `username` | `string` | Unique login identifier |
| `email` | `string` | Unique email address (also accepted at login) |
| `comercio` | `string` | Merchant/store name displayed in the footer and printed receipts |
| `nombre` | `string` | Operator's display name shown in the header greeting |
| `password_hash` | `string` | BCrypt digest derived from `password` and `password_salt` |
| `password_salt` | `string` | Per-user BCrypt salt generated on create/password change |

- **Virtual Attributes:** `attr_accessor :password` (and `:password_confirmation` via confirmation validation). Plaintext passwords are never stored in the database.
- **Callbacks:** `before_save :prepare_password` generates a fresh `BCrypt::Engine.generate_salt` and hashes `password` whenever `password` is present.
- **Validations:**
  - `username`, `comercio`, `nombre`: required (`presence: true`).
  - `username`, `email`: unique (`allow_blank: true`).
  - `username`: matches `/\A[-\w\._@]+\z/i`.
  - `email`: matches `/\A[-a-z0-9_+\.]+\@([-a-z0-9]+\.)+[a-z0-9]{2,}\z/i`.
  - `password`: required on `:create`, must match confirmation, minimum length `4` (`allow_blank: true`).
- **Key Methods:**
  - `User.authenticate(login, pass)` — Looks up the user by `username` or `email` and verifies `password_hash == encrypt_password(pass)`.
  - `#encrypt_password(pass)` — Computes `BCrypt::Engine.hash_secret(pass, password_salt)`.

---

### 2. `Card` (`app/models/card.rb`)

Registry of known/pre-registered payment cards used to auto-populate cardholder details during checkout.

| Column | Type | Purpose |
| --- | --- | --- |
| `card_number` | `string (limit 8)` | Card identifier looked up when clicking **Validar** |
| `first_name` | `string` | Cardholder first name |
| `last_name` | `string` | Cardholder last name |
| `card_expires_on` | `date` | Card expiration date (month & year) |

- Managed through `CardsController` (`/cards`) and queried by `OrdersController#create` via `Card.find_by(card_number: ...)`.

---

### 3. `Order` (`app/models/order.rb`)

Represents a payment purchase attempt submitted by a merchant.

| Column | Type | Purpose |
| --- | --- | --- |
| `amount` | `integer` | Purchase amount in whole currency units |
| `ip_address` | `string` | Client IP address (`request.remote_ip`) sent to the gateway |
| `first_name` | `string` | Cardholder first name |
| `last_name` | `string` | Cardholder last name |
| `card_type` | `string` | Card brand (`visa`, `master`, `discover`, `american_express`) |
| `card_expires_on` | `date` | Card expiration date |
| `finana` | `integer` | Financing installment count (*cuotas*, `1..36`) |
| `description` | `string` | Optional order description |

- **Associations:** `has_many :transactions, class_name: "OrderTransaction"`.
- **Virtual Attributes (Never Persisted):**
  - `card_number` — Sensitive PAN kept in memory only for the gateway call.
  - `card_verification` — 3- to 4-digit CVV/PIN kept in memory only for the gateway call.
- **Validations:**
  - `card_number`: `presence: true`.
  - `card_verification`: `presence: true`, `length: { in: 3..4 }`.
  - `amount`: `presence: true`, `numericality: true`.
- **Key Methods:**
  - `#price_in_cents` — Converts `amount` to integer cents via `(amount * 100).round`.
  - `#purchase` — Builds an `ActiveMerchant::Billing::CreditCard`, calls `GATEWAY.purchase(price_in_cents, credit_card, purchase_options)`, creates an `OrderTransaction` audit record, and returns `response.success?`.

---

### 4. `OrderTransaction` (`app/models/order_transaction.rb`)

Immutable audit trail recording every gateway purchase attempt and response for an `Order`.

| Column | Type | Purpose |
| --- | --- | --- |
| `order_id` | `integer` | Foreign key referencing `orders.id` |
| `action` | `string` | Gateway operation name (e.g. `"purchase"`) |
| `amount` | `integer` | Amount charged in cents |
| `success` | `boolean` | Whether the gateway approved the transaction |
| `authorization` | `string` | Gateway authorization / reference code |
| `message` | `string` | Gateway status or error message |
| `params` | `text` | YAML-serialized hash (`serialize :params, coder: YAML`) of raw gateway parameters |

- **Associations:** `belongs_to :order`.
- **Key Method:** `#response=(response)` unpacks `ActiveMerchant::Billing::Response` fields (`success?`, `authorization`, `message`, `params`) and rescues `ActiveMerchant::ActiveMerchantError` so gateway failures are safely captured as failed transactions instead of unhandled exceptions.

---

## Multi-Tenant Store, Catalog & Inventory Models

In addition to `User`, `Card`, `Order`, and `OrderTransaction`, the store POS extension adds:

### 5. `Store` (`app/models/store.rb`) & `StoreScoped` (`app/models/concerns/store_scoped.rb`)
- Each merchant account belongs to a `Store` (`name`, unique `slug`, `currency`, `transfer_alias`, `transfer_cvu`, `transfer_holder_name`).
- `ApplicationController` sets `Current.store` from `current_user.store` on every authenticated request.
- `Product`, `Order`, and `StockMovement` include `StoreScoped`, which provides `belongs_to :store`, `for_store(store)` scoping, and `before_validation :assign_current_store` on create; controllers always query through `current_store` so tenants can never read or mutate each other's records.
- *(Note: The legacy 2011 `cards` table and `Card` model were dropped in `DropCardsTable` — zero raw card numbers are stored.)*

### 6. `Product` (`app/models/product.rb`)
- `StoreScoped` catalog item with `ean` (unique per store when present), `name`, `description`, `price` (`decimal(10,2)`), `stock_quantity` (integer, default `0`), `min_stock_threshold` (integer, default `5`), `active`, and `has_one_attached :photo` (Active Storage).
- Provides `low_stock?` (`stock_quantity <= min_stock_threshold`) and `Product.find_by_ean(code)`.

### 7. `OrderItem` (`app/models/order_item.rb`)
- Line items belonging to an `Order` (optional `belongs_to :product`).
- Snapshots `product_name`, `ean`, and `unit_price` at purchase time and computes `subtotal = unit_price * quantity`, ensuring historical receipts remain accurate even if product prices or names change later.

### 8. `StockMovement` (`app/models/stock_movement.rb`)
- Immutable `StoreScoped` inventory ledger recording `movement_type` (`"sale"`, `"restock"`, `"adjustment"`), `delta`, `stock_after`, `note`, and references to `product`, `order` (optional), and `user` (optional).
- `StockMovement.record!` wraps the update inside `product.with_lock` for concurrency safety and allows negative stock on sales so checkout is never blocked.
- `Order#deduct_stock_once!` atomically deducts stock for all `order_items` exactly once when an order becomes `approved` (safe against duplicate Mercado Pago webhooks or polling).

### 9. `Customer`, `LoyaltyRule` & `LoyaltyTransaction` (`app/models/customer.rb`, `loyalty_rule.rb`, `loyalty_transaction.rb`)
- `Customer` (`StoreScoped`) stores shopper contact details, social handles (`instagram_handle`, `facebook_handle`, `tiktok_handle`), unique `loyalty_code` (`FID-XXXXXX`), and atomic `points_balance`.
- `LoyaltyRule` (`StoreScoped`) defines quantity, day-of-week, payment-method, and visit-milestone accelerators evaluated by `Loyalty::Calculator` (best single accelerator wins; points earned on net amount paid).
- `LoyaltyTransaction` records immutable `earn`, `redeem`, and `adjust` ledger entries via `LoyaltyTransaction.record!`.

### 10. `Invoice` (`app/models/invoice.rb`) & Store Fiscal Fields
- `Store` includes CUIT (Argentine Modulo-11 validated), `tax_condition` (`monotributo`, `responsable_inscripto`, `exento`), `monotributo_category` (`A`–`K`), `fiscal_activity_type` (`goods` / `services`), `punto_de_venta`, `prior_12m_external_revenue`, `monotributo_warn_pct`, `monotributo_critical_pct`, and `arca_environment` (`mock`, `homologacion`, `produccion`).
- `Invoice` (`StoreScoped`) stores authorized electronic vouchers (`factura_c` = `cbte_tipo 11`, `nota_credito_c` = `cbte_tipo 13`, schema ready for `factura_a`/`factura_b`), unique `(store_id, punto_de_venta, cbte_tipo, cbte_nro)`, `associated_invoice_id` for credit notes, `cae`, `cae_due_date`, `public_token`, and official RG 4892/2020 Base64 JSON QR generation (`#arca_qr_url`, `#arca_qr_svg`).
- `Fiscal::MonotributoMonitor` computes rolling 365-day net invoiced revenue (`facturas - credit_notes + prior_12m_external_revenue`) against `config/monotributo_scales.yml`.

---

## Database Storage & Migrations

- **Schema:** `db/schema.rb` (`ActiveRecord::Schema[8.1]`).
- **Migrations:** Historical migrations plus Rails 8.1 migrations for Mercado Pago, Multi-Tenancy (`stores`), Active Storage, `products`, `order_items`, and `stock_movements`.
- **SQLite File Paths (`config/database.yml`):**
  - `development`: `db/development.sqlite3`
  - `test`: `db/test.sqlite3`
  - `production`: `storage/production.sqlite3` (designed for a single persistent Docker volume at `/rails/storage`)
