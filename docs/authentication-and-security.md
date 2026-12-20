# Authentication & Security

Fidecard Pagos uses session-based merchant authentication backed by `BCrypt` password hashing, Rails CSRF/CSP middleware, Strong Parameters, and sensitive parameter log filtering.

---

## Authentication Flow

```mermaid
flowchart TD
    Req["Incoming Request"] --> Public{"Public Route? (/login, /signup, /sessions, /up)"}
    Public -->|Yes| Action["Execute Controller Action"]
    Public -->|No| Check{"session[:user_id] resolves to User?"}
    Check -->|Yes| Action
    Check -->|No| Store["Store request.url in session[:return_to]"]
    Store --> Redirect["Redirect to /login with alert"]
    Redirect --> LoginForm["POST /sessions (login + password)"]
    LoginForm --> Verify{"User.authenticate(login, password)"}
    Verify -->|Invalid| Fail["Render sessions/new (422 Unprocessable Content)"]
    Verify -->|Valid| SetSession["Set session[:user_id] = user.id"]
    SetSession --> Return["redirect_to_target_or_default(root_url)"]
```

---

## `ControllerAuthentication` (`lib/controller_authentication.rb`)

Included in `ApplicationController` so every controller and view shares these helpers:

| Method | Visibility | Behavior |
| --- | --- | --- |
| `current_user` | Controller & View helper | Memoizes `User.find_by(id: session[:user_id])` when `session[:user_id]` is set (gracefully returns `nil` on stale session IDs). |
| `logged_in?` | Controller & View helper | Returns `current_user.present?`. |
| `login_required` | `before_action` filter | Saves `request.url` in `session[:return_to]` and redirects to `login_url` with alert `"Por favor ingrese sus credenciales."`. |
| `redirect_to_target_or_default(default, *args)` | Controller & View helper | Redirects to `session[:return_to]` (or `default`) and clears `session[:return_to]`. |

### Access Control Matrix

| Controller | Unauthenticated Access | Authenticated Access |
| --- | --- | --- |
| `SessionsController` | `new`, `create`, `destroy` | `new`, `create`, `destroy` |
| `UsersController` | `new`, `create` | `new`, `create`, `edit`, `update` (scoped to `current_user`) |
| `OrdersController` | Redirects to `/login` | `new`, `create` |
| `CardsController` | Redirects to `/login` | Full CRUD (`index`, `show`, `new`, `create`, `edit`, `update`, `destroy`) |
| `Rails::HealthController` | `GET /up` | `GET /up` |

---

## Security Controls

### Password Storage & Session Hardening
- Passwords are hashed using `BCrypt::Engine.hash_secret(pass, password_salt)` with a unique `BCrypt::Engine.generate_salt` per user.
- `User.authenticate(login, pass)` accepts either `username` or `email` and uses `ActiveSupport::SecurityUtils.secure_compare` for constant-time digest verification.
- `SessionsController#create` and `#destroy` call `reset_session` to prevent session fixation; `store_target_location` stores relative `request.fullpath` only and validates `safe_return_path` (single leading `/`, rejecting `//`).
- Rails 8 native `rate_limit` protects `SessionsController#create`, `UsersController#create`, `Public::CheckoutsController#confirm`, and `Webhooks::MercadoPagoController#create`.

### Zero Card Storage (PCI-Safe)
- Fidecard Pagos **never stores credit or debit card numbers (PAN) or CVVs**. The legacy 2011 `cards` table and `ActiveMerchant`/`PayPal` flow were completely removed.
- **Mercado Pago Card Payment Brick** tokenizes cards directly in the browser; only a one-time `card_token` reaches Rails.
- `config/initializers/filter_parameter_logging.rb` filters `:card_token`, `:passw`, `:email`, `:secret`, `:token`, `:_key`, `:crypt`, `:salt`, `:certificate`, `:otp`, `:ssn`, `:cvv`, and `:cvc` from all Rails logs.

### Server-Side Catalog Pricing & Strong Parameters
- Every mutating controller restricts mass assignment via explicit allowlists (`OrdersController#order_params`, `ProductsController#product_params`, `UsersController#user_params`, `UsersController#store_transfer_params`).
- `OrdersController#sanitized_order_params` validates submitted `product_id`s against `current_store.products`, and `OrderItem` + `Order#compute_amount_from_items` authoritatively snapshot `unit_price`, `product_name`, and `ean` from the store's catalog `Product` server-side so client price tampering is impossible.

### Session, CSRF, and CSP
- Cookie store configured in `config/initializers/session_store.rb`, encrypted and signed using Rails `SECRET_KEY_BASE`.
- `ApplicationController` enforces `protect_from_forgery with: :exception`.
- `app/views/layouts/application.html.erb` and `public_checkout.html.erb` emit `<%= csrf_meta_tags %>` and `<%= csp_meta_tag %>`.

---

## Multi-Tenancy Isolation (`Store` + `Current.store`)

Fidecard Pagos enforces row-level multi-tenancy via a first-class **`Store`** tenant model:
- Every `User` belongs to a `Store` (`role: "owner"` or `"cashier"`). Signing up at `/signup` automatically creates a `Store` from `comercio`.
- `ApplicationController` sets `Current.user` and `Current.store` per request (`ActiveSupport::CurrentAttributes`).
- Tenant-owned models (`Product`, `Order`, `StockMovement`) include the `StoreScoped` concern (`belongs_to :store`).
- All authenticated controllers explicitly scope lookups through `current_store` (`current_store.products.find(...)`, `current_store.orders.find(...)`), returning `404 Not Found` on any cross-tenant access attempt.
- Sessionless webhooks (`POST /webhooks/mercado_pago`) resolve orders by `external_reference` / `external_order_id` after verifying the HMAC-SHA256 signature, and public customer checkout (`/pay/:token`) resolves a single unexpired order by its unguessable `public_token`.

---

## Production Hardening Checklist

Before deploying to a live environment:
1. Set a cryptographically random `SECRET_KEY_BASE` environment variable (generate with `bin/rails secret`).
2. Configure production Mercado Pago credentials (`MERCADO_PAGO_ACCESS_TOKEN`, `MERCADO_PAGO_PUBLIC_KEY`, `MERCADO_PAGO_POS_ID`, `MERCADO_PAGO_WEBHOOK_SECRET`) and set `MERCADO_PAGO_MOCK=false`.
3. Terminate TLS at a reverse proxy (or enable Kamal's `proxy.ssl: true`) and enable `config.assume_ssl = true` and `config.force_ssl = true` in `config/environments/production.rb`.
4. Schedule daily online SQLite backups using `bin/backup-db` (see `DEPLOYMENT.md`).
