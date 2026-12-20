# Development & Testing

---

## Local Setup

### Prerequisites
- **Ruby `4.0.6`** (configured in `.ruby-version` and `.tool-versions` for `asdf` / `mise` / `rbenv`)
- **SQLite 3** (`>= 3.8.0`)
- **Docker** (optional — required only for containerized builds/deploys)

### Install & Run

```bash
# Install Ruby gems
bundle install

# Create and migrate development & test databases
bin/rails db:prepare

# Start the development server on http://localhost:3000
bin/rails server
```

### Useful Commands

```bash
# Inspect all routes
bin/rails routes

# Open an interactive Rails console
bin/rails console

# Verify Zeitwerk autoloading & eager loading
bin/rails zeitwerk:check

# Generate a new SECRET_KEY_BASE
bin/rails secret

# Test production asset compilation with Propshaft
RAILS_ENV=production SECRET_KEY_BASE_DUMMY=1 bin/rails assets:precompile
RAILS_ENV=production SECRET_KEY_BASE_DUMMY=1 bin/rails assets:clobber
```

---

## Environment Variables

| Variable | Environments | Required | Description |
| --- | --- | --- | --- |
| `SECRET_KEY_BASE` | Production | Yes | Secret used to sign and encrypt session cookies and tokens |
| `RAILS_ENV` | All | No (default: `development`) | Rails runtime environment (`development`, `test`, `production`) |
| `RAILS_LOG_LEVEL` | Production | No (default: `info`) | Logger verbosity (`debug`, `info`, `warn`, `error`) |
| `RAILS_MAX_THREADS` | All | No (default: `3` Puma / `5` DB) | Puma thread pool and SQLite connection pool size |
| `PORT` | All | No (default: `3000`) | Listening port for Puma (or host port in `compose.yaml`) |
| `MERCADO_PAGO_MOCK` | All | No (auto `true` in test & keyless dev) | Enables zero-network, zero-cost Mercado Pago mock gateway & POS simulator |
| `MERCADO_PAGO_PUBLIC_KEY` | Dev / Prod | For real Card Brick | Mercado Pago frontend Public Key |
| `MERCADO_PAGO_ACCESS_TOKEN` | Dev / Prod | For real MP API | Mercado Pago backend Access Token (`APP_USR-...`) |
| `MERCADO_PAGO_POS_ID` | Dev / Prod | For real Dynamic QR | Mercado Pago POS `external_id` (create with `bin/rails mercado_pago:setup_pos`) |
| `MERCADO_PAGO_WEBHOOK_SECRET` | Dev / Prod | For real webhooks | HMAC-SHA256 webhook signature secret from Mercado Pago Developers |
| `MERCADO_PAGO_LOCALE` | All | No (default: `es-AR`) | Mercado Pago Brick locale (`es-AR`, `es-UY`, `es-CL`, `es-MX`, `pt-BR`) |
| `MERCADO_PAGO_NOTIFICATION_URL` | Prod | Optional | Public HTTPS URL for Mercado Pago webhook delivery |
| `DEFAULT_PAYMENT_PROVIDER` | All | No (auto-detected) | Default POS tab (`mercado_pago_qr`, `mercado_pago`, or `paypal`) |
| `paypal_login` | Dev / Prod | Optional (has sandbox default) | ActiveMerchant PayPal API username |
| `paypal_pass` | Dev / Prod | Optional (has sandbox default) | ActiveMerchant PayPal API password |
| `paypal_signature` | Dev / Prod | Optional (has sandbox default) | ActiveMerchant PayPal API signature |

See `.env.example` for a ready-to-copy environment template.

---

## Test Suite

The test suite uses **Minitest**, **Rails Fixtures**, **Mocha**, and ActiveMerchant's **`BogusGateway`** (automatically enabled when `Rails.env.test?`).

### Running Tests

```bash
# Run the full test suite
bin/rails test

# Run only model tests
bin/rails test test/models

# Run only controller integration tests
bin/rails test test/controllers

# Run a single test file
bin/rails test test/controllers/orders_controller_test.rb
```

### Test Structure

```text
test/
├── test_helper.rb                         # Configures fixtures, Mocha, and sign_in_as helper
├── fixtures/
│   ├── users.yml                          # Pre-hashed BCrypt users ("foo", "bar", password: "secret")
│   ├── cards.yml                          # Test cards ("1" and "2") matching BogusGateway numbers
│   ├── orders.yml                         # Sample orders
│   └── order_transactions.yml             # Sample approved and failed transactions
├── models/
│   ├── card_test.rb                       # Card creation and lookup
│   ├── order_test.rb                      # Validations, price_in_cents, BogusGateway approval & decline
│   ├── order_transaction_test.rb          # Gateway response unpacking & YAML params serialization
│   └── user_test.rb                       # Spanish-localized validations, BCrypt hashing, authentication
├── controllers/
│   ├── cards_controller_test.rb           # Auth guard + full CRUD integration tests
│   ├── orders_controller_test.rb          # Auth guard, Validar lookup, invalid order, success & failure receipts
│   ├── sessions_controller_test.rb        # Login success/failure and logout
│   └── users_controller_test.rb           # Signup and authenticated profile edit/update
└── helpers/
    └── cards_helper_test.rb               # View helper test suite
```

### Integration Test Helper

`ActionDispatch::IntegrationTest` defines `sign_in_as(user, password: "secret")` in `test/test_helper.rb`, which posts to `/sessions` to establish a real authenticated cookie session for controller tests.

---

## End-to-End Browser Tests (Playwright) & Local CI

Playwright E2E tests live in `e2e/` (isolated from the Ruby/Docker production image) and execute real browser JavaScript (Stimulus controllers, Turbo Drive/Frames, touch keypad drawer, installments chips, QR SVG rendering, iOS anti-zoom `>= 16px` input checks, `>= 44px` touch target checks, and overflow checks) across **iPhone 15 (WebKit / iOS Safari)**, **Android Pixel 7 (Chromium)**, and **Desktop Chrome**.

```bash
# Run full local CI (Zeitwerk + Minitest + Playwright on iPhone, Android & Desktop)
bin/ci

# Run all E2E tests (auto-installs Chromium & WebKit on first run)
bin/e2e

# Run only iPhone (WebKit / iOS Safari) or Android (Pixel 7)
npm --prefix e2e run test:iphone
npm --prefix e2e run test:android
npm --prefix e2e run test:mobile

# Run against a custom URL (e.g. Docker container on port 3000)
E2E_BASE_URL=http://localhost:3000 bin/e2e

# Open the interactive HTML report (with attached iPhone/Android screenshots)
npm --prefix e2e run report
```

If no server is already listening on `E2E_BASE_URL`, Playwright automatically boots `MERCADO_PAGO_MOCK=true bin/rails server -p 3000`.

---

## Deployment

For Docker, Docker Compose, and Kamal production deployment instructions, see [`DEPLOYMENT.md`](../DEPLOYMENT.md).
