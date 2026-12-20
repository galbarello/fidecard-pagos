# Architecture Overview

**Fidecard Pagos** (Rails application module `Jqueryblog::Application`) is a server-rendered monolithic Ruby on Rails 8.1 web application designed for point-of-sale (POS) and mobile electronic payment entry.

---

## High-Level Component Diagram

```mermaid
flowchart TD
    subgraph Client["Client Layer (Installable PWA)"]
        UI["ERB Views + Tailwind CSS v4 (Mobile-First)"]
        Hotwire["Hotwire (Turbo + Stimulus POS Keypad & Cuotas Slider)"]
        Fonts["LCDDotRegular / Digital7 Webfonts"]
    end

    subgraph Edge["HTTP & Serving Layer"]
        Thruster["Thruster (HTTP/2 · Gzip · Static Asset Cache)"]
        Puma["Puma Web Server (Multi-threaded)"]
    end

    subgraph App["Rails 8.1 Application"]
        Router["config/routes.rb"]
        Controllers["Controllers (Orders · Cards · Sessions · Users)"]
        AuthLib["lib/controller_authentication.rb"]
        Helpers["Helpers (LayoutHelper · ErrorMessagesHelper)"]
        Models["Active Record Models (User · Card · Order · OrderTransaction)"]
        I18n["I18n (Default Locale :es)"]
        Propshaft["Propshaft Asset Pipeline"]
    end

    subgraph External["Persistence & External Services"]
        SQLite[("SQLite 3")]
        ActiveMerchant["ActiveMerchant::Billing::GATEWAY"]
    end

    UI --> Thruster
    Hotwire --> UI
    Fonts --> UI
    Thruster --> Puma
    Puma --> Router
    Router --> Controllers
    Controllers --> AuthLib
    Controllers --> Helpers
    Controllers --> Models
    Helpers --> I18n
    Puma --> Propshaft
    Models --> SQLite
    Models --> ActiveMerchant
```

---

## Request Lifecycle

1. **Ingress:** In production Docker deployments, **Thruster** (`bin/thrust`) listens on port `80`, serves fingerprinted static assets from `public/assets`, applies HTTP compression, and proxies dynamic requests to **Puma** on port `3000`.
2. **Routing & Middleware:** `config/routes.rb` maps incoming HTTP requests to controller actions and provides a built-in `/up` health check (`rails/health#show`).
3. **Authentication Guard:** Protected controllers (`OrdersController`, `CardsController`, and profile actions on `UsersController`) execute `before_action :login_required` provided by `ControllerAuthentication` (autoloaded from `lib/` via Zeitwerk `config.autoload_lib`).
4. **Domain Execution:** Controllers permit parameters via Strong Parameters, delegate business logic and validation to Active Record models, and (for order purchases) invoke the configured ActiveMerchant `::GATEWAY`.
5. **View Rendering & Localization:** ERB templates render inside `app/views/layouts/application.html.erb` using Spanish (`:es`) validation and date/time translations from `config/locales/es.yml`. Validation errors are rendered via `ErrorMessagesHelper::FormBuilderAdditions#error_messages` (mixed into `ActionView::Helpers::FormBuilder` via `config/initializers/error_messages.rb`).

---

## Frontend, Hotwire & PWA (Propshaft + Tailwind CSS)

Static assets live under `app/assets/` and `app/javascript/`, compiled without Node.js via **tailwindcss-rails** and served by **Propshaft** and **importmap-rails**:

- **Stylesheets (`app/assets/tailwind/application.css` → `app/assets/builds/tailwind.css`):**
  - Tailwind CSS v4 mobile-first responsive utilities, safe-area inset helpers, `.lcddisplay` dot-matrix receipt styling, and `@font-face` declarations for `LCDDotRegular` and `Digital7` (`app/assets/stylesheets/font/`).
- **JavaScript (`app/javascript/` via Importmap):**
  - `@hotwired/turbo-rails` (SPA-like transitions, Turbo confirm dialogs) and `@hotwired/stimulus`.
  - `barcode_scanner_controller.js` — Live rear-camera EAN barcode scanner using native `BarcodeDetector` on Android Chrome with `@zxing/browser` fallback on iOS Safari (supports both form-fill mode and cashier `event` mode).
  - `photo_capture_controller.js` — Client-side rear-camera photo capture & JPEG compression before Active Storage upload.
  - `cart_controller.js` — Mobile Cashier live cart (built with safe DOM APIs), scan-to-cart lookup, low/zero-stock warning banner, Cash *vuelto* calculator, Transferencia, QR, and Apple/Google Pay checkout submission.
  - `clipboard_controller.js` — One-tap clipboard copy for Transferencia Alias/CVU and `/pay/:token` payment links.
  - `keypad_controller.js` — Optional touch-friendly POS numeric keypad drawer (mobile devices default to native `inputmode="decimal"` / `"numeric"` keyboards).
  - `mercado_pago_controller.js` & `order_status_controller.js` — Card Payment Brick tokenization and live QR/wallet status polling.
  - `payment_tabs_controller.js`, `range_controller.js`, and `flash_controller.js` — Payment tabs, installments slider, and dismissible flash banners.
- **Navigation & Responsive Layout:**
  - Desktop (`>= 640px`): two-row dark header with brand/title + `Perfil`/`Salir` on row 1 and store tabs (`Caja`, `Cobrar`, `Productos`, `Stock`, `Ventas`) on row 2.
  - Mobile (`< 640px`): fixed thumb-friendly bottom tab bar (`Caja`, `Productos`, `Stock`, `Ventas`, `Cobrar`) with `safe-bottom` inset support.
  - Customer checkout (`/pay/:token`): minimal unauthenticated `public_checkout.html.erb` layout.
- **PWA (`app/views/pwa/` & `public/icon.{svg,png}`):**
  - `GET /manifest` and `GET /service-worker` enable fullscreen home-screen installation on iOS, Android, and POS tablets while keeping all payment POST requests network-only.
- **Images (`app/assets/images/`):**
  - `encabezado_1.jpg` (responsive merchant portal header banner).

---

## Internationalization (I18n)

- **Default Locale:** `:es` (Spanish), configured in `config/application.rb`.
- **Available Locales:** `[:en, :es]`.
- **Translation Files:**
  - `config/locales/es.yml` — Complete Spanish translations for dates, times, numbers, currency, Active Record validation errors, and form submit labels.
  - `config/locales/en.yml` — English fallback translations.
- Production enables `config.i18n.fallbacks = true`.

---

## Repository Directory Map

```text
.
├── app/
│   ├── assets/              # Propshaft images, javascripts, stylesheets, and LCD webfonts
│   ├── controllers/         # Application, Cards, Orders, Sessions, Users controllers
│   ├── helpers/             # LayoutHelper (title), ErrorMessagesHelper (f.error_messages)
│   ├── models/              # ApplicationRecord, Card, Order, OrderTransaction, User
│   └── views/               # ERB templates (layouts, orders, cards, sessions, users)
├── bin/                     # Rails, Rake, Thrust, Kamal, and docker-entrypoint binstubs
├── config/
│   ├── environments/        # development.rb, production.rb, test.rb
│   ├── initializers/        # active_merchant.rb, error_messages.rb, filter_parameter_logging.rb, session_store.rb
│   ├── locales/             # es.yml, en.yml
│   ├── application.rb       # Rails 8.1 defaults, autoload_lib, I18n config
│   ├── database.yml         # SQLite configuration per environment
│   ├── deploy.yml           # Kamal remote Docker deployment specification
│   ├── puma.rb              # Puma server thread/port configuration
│   ├── routes.rb            # Application URL routing
│   └── storage.yml          # Active Storage disk configuration
├── db/
│   ├── migrate/             # 10 versioned Active Record migrations (2011–present)
│   ├── schema.rb            # Authoritative ActiveRecord::Schema[8.1]
│   └── seeds.rb             # Seed data script
├── docs/                    # Technical documentation suite
├── lib/
│   └── controller_authentication.rb  # Shared session authentication module
├── test/
│   ├── controllers/         # ActionDispatch::IntegrationTest controller suites
│   ├── fixtures/            # YAML test fixtures (users, cards, orders, order_transactions)
│   ├── helpers/             # ActionView::TestCase helper tests
│   └── models/              # ActiveSupport::TestCase model tests
├── Dockerfile               # Multi-stage Ruby 4.0.6 + Thruster production image
├── compose.yaml             # Docker Compose single-host deployment
└── DEPLOYMENT.md            # Docker & Kamal deployment runbook
```
