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

### Password Storage
- Passwords are hashed using `BCrypt::Engine.hash_secret(pass, password_salt)` with a unique `BCrypt::Engine.generate_salt` per user.
- `User.authenticate(login, pass)` accepts either `username` or `email`.

### Sensitive Card Data Handling
- `Order#card_number` and `Order#card_verification` are Ruby `attr_accessor` virtual attributes — they are **never stored** in the `orders` database table.
- `config/initializers/filter_parameter_logging.rb` filters `:card_number`, `:card_verification`, `:passw`, `:email`, `:secret`, `:token`, `:_key`, `:crypt`, `:salt`, `:certificate`, `:otp`, `:ssn`, `:cvv`, and `:cvc` from all Rails logs.

### Strong Parameters
Every mutating controller restricts mass assignment via explicit allowlists:
- `CardsController#card_params`: `:card_number`, `:first_name`, `:last_name`, `:card_expires_on`.
- `OrdersController#order_params`: `:card_number`, `:first_name`, `:last_name`, `:amount`, `:card_type`, `:finana`, `:card_verification`, `:card_expires_on`, `:description`.
- `UsersController#user_params`: `:comercio`, `:nombre`, `:username`, `:email`, `:password`, `:password_confirmation`.

### Session, CSRF, and CSP
- Cookie store configured in `config/initializers/session_store.rb` (`key: "_jqueryblog_session"`), encrypted and signed using Rails `SECRET_KEY_BASE`.
- `ApplicationController` enforces `protect_from_forgery with: :exception`.
- `app/views/layouts/application.html.erb` emits `<%= csrf_meta_tags %>` and `<%= csp_meta_tag %>`.

---

## Multi-Tenancy Isolation (`Store` + `Current.store`)

Fidecard Pagos enforces row-level multi-tenancy via a first-class **`Store`** tenant model:
- Every `User` belongs to a `Store` (`role: "owner"` or `"cashier"`). Signing up at `/signup` automatically creates a `Store` from `comercio`.
- `ApplicationController` sets `Current.user` and `Current.store` per request (`ActiveSupport::CurrentAttributes`).
- Tenant-owned models (`Card`, `Order`, and future `Product` / `StockMovement`) include the `StoreScoped` concern (`belongs_to :store`).
- All authenticated controllers explicitly scope lookups through `current_store` (`current_store.cards.find(...)`, `current_store.orders.find(...)`), returning `404 Not Found` on any cross-tenant access attempt.
- Sessionless webhooks (`POST /webhooks/mercado_pago`) resolve orders by `external_reference` / `external_order_id` after verifying the HMAC-SHA256 signature, preserving `order.store_id`.

---

## Production Hardening Checklist

Before deploying to a live environment:
1. Set a cryptographically random `SECRET_KEY_BASE` environment variable (generate with `bin/rails secret`).
2. Supply production `paypal_login`, `paypal_pass`, and `paypal_signature` environment variables and switch `ActiveMerchant::Billing::Base.mode` out of `:test` when ready for live billing.
3. Terminate TLS at a reverse proxy (or enable Kamal's `proxy.ssl: true`) and enable `config.assume_ssl = true` and `config.force_ssl = true` in `config/environments/production.rb`.
