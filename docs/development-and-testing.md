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
| `DEFAULT_PAYMENT_PROVIDER` | All | No (auto-detected) | Default POS tab (`mercado_pago_qr`, `transfer`, `express_wallet`, or `mercado_pago`) |

See `.env.example` for a ready-to-copy environment template.

---

## Local CI & Test Suite

The application ships with a local Rails 8.1 CI runner (`bin/ci` configured in `config/ci.rb`) that runs:
1. **Zeitwerk eager load** (`bin/rails zeitwerk:check`)
2. **RuboCop Omakase** (`bundle exec rubocop`)
3. **Bundler-Audit** (`bundle exec bundle-audit check`)
4. **Brakeman** (`bundle exec brakeman --no-pager -q -x Ruby2Shell`)
5. **Minitest** (`bin/rails test` — unit, model, controller, webhook, and multi-tenancy tests)
6. **Playwright E2E** (`bin/e2e` — across `iphone-safari` iPhone 15 WebKit, `android-chrome` Pixel 7 Chromium, and `desktop-chrome`)

### Running Tests

```bash
# Run full local CI (lint, security scans, Minitest, and 3-device Playwright E2E)
bin/ci

# Run Minitest suite only (offline)
bin/rails test

# Run Playwright E2E suite only (requires Docker Compose running on http://localhost:3000)
bin/e2e
```

### Integration Test Helper

`ActionDispatch::IntegrationTest` defines `sign_in_as(user, password: "secret")` in `test/test_helper.rb`, and `ActiveSupport::TestCase` clears `Rails.cache` and resets `Current` between tests so rate-limit and tenant state never leak across runs.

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
