# AGENTS.md — Fidecard Pagos Engineering Guide

This repository is a multi-tenant **Ruby on Rails 8.1 + Hotwire (Turbo & Stimulus) + Tailwind CSS v4** point-of-sale, loyalty, and electronic invoicing (`ARCA`) application for Argentine neighborhood merchants (`barrio`, `comercio`, `cooperativa`).

All coding agents working in this repo must follow these enforced architectural, product, security, and testing decisions.

---

## 1. Settled Tech Stack & Product Scope
- **Stay on Rails 8.1 + Hotwire (`docs/rfcs/002-post-pmf-tech-stack-and-scaling-upgrades.md`):** Do **not** propose rewrites (Node, Rust, Go, Elixir, C#) or add Node/Webpack/jQuery dependencies. Use Importmap, Stimulus, Tailwind CSS v4, SQLite3, and Solid Queue.
- **Argentina-First Payments (`docs/rfcs/001-international-apple-google-pay-stripe.md`):** Focus on Cash, Transferencia, Mercado Pago Dynamic QR (interoperable with MODO/wallets), Mercado Pago Card Brick, and Express Wallet links (`/pay/:token` for Apple Pay / Google Pay). **Stripe / international expansion is deferred post-PMF.**
- **PMF & Demo First (`docs/strategy-wardley-map.md`):** Keep `/hola` (landing/pricing) and `/demo` (1-click `Demo::StoreSeeder`) working cleanly. Post-PMF bets (Agentic Shopping, Dynamic Algorithmic Pricing, full Coop profit-split payouts) are out of scope unless explicitly requested.

## 2. Mobile-First UI & Argentine UX (`docs/design-system.md`)
- **Language & Formatting:** All user-facing copy is Argentine Spanish (`es-AR`), currency is ARS (`$`), and prices use `.fc-money` (`tabular-nums`).
- **Mobile Ergonomics:** Maintain `>= 44px` tap targets, `>= 16px` (`text-base`) input font sizes to prevent iOS Safari auto-zoom, and **zero horizontal overflow** across iPhone, Android, and Desktop.
- **Zero-Cost Merchant Sharing:** Prefer `https://wa.me/...` WhatsApp links and social handles over paid SMS/email providers.

## 3. CQRS & Domain Architecture (`docs/rfcs/004-domain-objects-cqrs-lite-scaling-plan.md`)
- **Thin Controllers (`app/controllers/`):** Controllers are HTTP adapters only. Handle `login_required`, `current_store` scoping, `require_entitlement!`, strong parameters, and HTML/Turbo/JSON responses. Do **not** embed multi-step business logic or complex SQL aggregations in controllers.
- **Commands (`app/commands/`):** All state-changing business workflows live in command objects (e.g., `Orders::CreateAndCharge`, `Orders::ApplyPaymentResult`, `Orders::Cancel`, `Orders::ConfirmTransfer`, `Orders::RefreshStatus`). Commands must guard invalid states, wrap ledger/stock/loyalty mutations in transactions/locks, and be **idempotent** on retries/webhooks.
- **Queries (`app/queries/`):** Multi-table reads, date-window aggregations, and reporting belong in query objects (e.g., `Sales::DailySummaryQuery`, `Fiscal::Rolling12mRevenueQuery`).
- **Domain Services (`app/services/`):** Organize domain logic into explicit namespaces: `billing/`, `fiscal/`, `loyalty/`, `payments/`, and `demo/`.
- **Background Jobs (`app/jobs/`):** Use Solid Queue (`Payments::ReconcileWebhookJob`) for async webhook reconciliation and retries.

## 4. Domain Rules (Loyalty, Fiscal & Entitlements)
- **Loyalty (`Loyalty::Calculator`):** **Best accelerator wins** (never stack multiple rule multipliers/discounts), and points are earned **strictly on net paid amount** after discounts/redemptions.
- **Fiscal / ARCA (`Fiscal::*`):** Support Factura C & Nota de Crédito C (`Fiscal::ArcaMockGateway` / `Fiscal::ArcaLiveGateway`) and rolling 12-month `Fiscal::MonotributoMonitor` warnings.
- **Strict Tenant Isolation:** Always scope records through `current_store` (never `Order.find(params[:id])` or `Product.find(...)` unscoped).
- **Pricing & Entitlements (`config/plans.yml`, `Billing::Entitlements`):**
  - New `Store` signups start on a 30-day `comercio` trial and automatically fall back to `barrio` (\$0, 10 Facturas C/month) when expired.
  - Gate paid features (`loyalty_program`, `accountant_csv_export`, `credit_notes`, `monotributo_alerts`, `multi_cuit_coop`) with `current_entitlements.allows?(...)` and `require_entitlement!`.
  - Plan upgrades use Mercado Pago Checkout Pro (`Billing::MercadoPagoCheckout`, `Billing::PlanActivator`) with `fidecard-plan-<store_id>-<plan_code>-<hex>` external references.
- **No Raw Card Data:** Never store PAN or CVV. Only PCI-safe tokens, Mercado Pago Dynamic QR, Transferencia, Express Wallet links, or Cash.

## 5. Gateway Parity & Offline Mock Mode
- **Zero-Network Dev/CI:** `MercadoPagoConfig.mock_mode?` and `arca_environment: "mock"` must allow full POS, billing checkout, and Factura C / Nota de Crédito C flows without external network calls.
- **Contract Parity:** Mock and Live adapters (`Payments::*` and `Fiscal::ArcaMockGateway` vs. `Fiscal::ArcaLiveGateway`) must keep identical public method signatures and return types, verified by `test/services/payments/gateway_contract_test.rb` and `test/services/fiscal/gateway_contract_test.rb`.

## 6. Testing & Local CI (`docs/TESTING_STRATEGY.md`)
- **Commands, Queries, Services & Jobs:** Every new command, query, service, or job must include unit tests in `test/commands/`, `test/queries/`, `test/services/`, or `test/jobs/`.
- **Controllers:** Keep `test/controllers/` focused on auth, tenant isolation, entitlement gates, and HTTP/JSON contracts.
- **Playwright E2E (`e2e/tests/`):** Reserve E2E specs for real browser behavior (Stimulus controllers, camera/EAN modal, QR SVG readability, horizontal overflow across iPhone/Android/Desktop).
- **Local CI Execution (No Paid GitHub Actions):**
  - Fast loop during development: `bin/test-fast` (`zeitwerk:check` + `rubocop` + `bin/rails test`).
  - Full pre-PR verification: `docker compose up -d --build && bin/ci` (adds `bundle-audit`, `brakeman`, and 3-device Playwright `bin/e2e`, and reports the required `ci/local-bin-ci` GitHub status check on clean `HEAD` commits so `master` PRs can merge).

## 7. Git & Workspace Conventions
- Never push directly to `master`; create a feature branch and open a PR.
- Keep `master.zip` untracked and excluded from commits (`git add --all -- ':!master.zip'`).
- Update `docs/rfcs/` when deferred architectural items are implemented.
