# Architecture Overview

**Fidecard Pagos** (Rails application module `Jqueryblog::Application`) is a server-rendered monolithic Ruby on Rails 8.1 web application designed for point-of-sale (POS) and mobile electronic payment entry.

---

## High-Level Component Diagram

```mermaid
flowchart TD
    subgraph Client["Client Layer"]
        UI["ERB Views + jQuery Mobile"]
        Keypad["jQuery On-Screen Keypad"]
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
    Keypad --> UI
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

## Frontend & Asset Pipeline (Propshaft)

Static assets live under `app/assets/` and are digested and served by **Propshaft**:

- **Stylesheets (`app/assets/stylesheets/`):**
  - `application.css` — Base styling, flash banners, `.lcddisplay` dot-matrix receipt box, `@font-face` declarations for `LCDDotRegular` and `Digital7` webfonts (`app/assets/stylesheets/font/`), and keypad styles.
  - `keyboard.css`, `scaffold.css` — Supporting UI styles.
- **JavaScript (`app/assets/javascripts/`):**
  - `jquery.js` / `jquery.min.js`, `rails.js` (jQuery UJS), `jquery.keypad.min.js` (touch keypad attached to `#order_amount` and `#order_card_verification`), `keyboard.js`, `application.js`.
- **Images (`app/assets/images/`):**
  - `encabezado_1.jpg` (merchant portal header banner) and `keyboard.png`.
- **External UI Assets:** The layout loads jQuery Mobile `1.0a3` and `jquery-mobile-960` grid CSS for mobile/POS form styling and disables jQuery Mobile AJAX form hijacking (`ajaxFormsEnabled: false`) so standard Rails redirects and status codes work reliably.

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
