# AGENTS.md — Fidecard Pagos Engineering Guide

This repository is a multi-tenant **Ruby on Rails 8.1 + Hotwire (Turbo & Stimulus) + Tailwind CSS v4** point-of-sale, loyalty, and electronic invoicing (`ARCA`) application for Argentine neighborhood merchants (`barrio`, `comercio`, `cooperativa`).

All coding agents working in this repo must follow these enforced architectural, security, and testing patterns.

---

## 1. CQRS & Domain Architecture
- **Thin Controllers (`app/controllers/`):** Controllers are HTTP adapters only. Handle `login_required`, `current_store` scoping, `require_entitlement!`, strong parameters, and HTML/Turbo/JSON responses. Do **not** embed multi-step business logic or complex SQL aggregations in controllers.
- **Commands (`app/commands/`):** All state-changing business workflows live in command objects (e.g., `Orders::CreateAndCharge`, `Orders::ApplyPaymentResult`, `Orders::Cancel`, `Orders::ConfirmTransfer`, `Orders::RefreshStatus`). Commands must guard invalid states, wrap ledger/stock/loyalty mutations in transactions/locks, and be **idempotent** on retries/webhooks.
- **Queries (`app/queries/`):** Multi-table reads, date-window aggregations, and reporting belong in query objects (e.g., `Sales::DailySummaryQuery`, `Fiscal::Rolling12mRevenueQuery`).
- **Domain Services (`app/services/`):** Organize domain logic into explicit namespaces: `billing/`, `fiscal/`, `loyalty/`, `payments/`, and `demo/`.
- **Background Jobs (`app/jobs/`):** Use Solid Queue (`Payments::ReconcileWebhookJob`) for async webhook reconciliation and retries.

## 2. Multi-Tenancy, Security & Entitlements
- **Strict Tenant Isolation:** Always scope records through `current_store` (never `Order.find(params[:id])` or `Product.find(...)` unscoped).
- **Pricing & Entitlements (`config/plans.yml`, `Billing::Entitlements`):**
  - New `Store` signups start on a 30-day `comercio` trial and automatically fall back to `barrio` (\$0, 10 Facturas C/month) when expired.
  - Gate paid features (`loyalty_program`, `accountant_csv_export`, `credit_notes`, `monotributo_alerts`, `multi_cuit_coop`) with `current_entitlements.allows?(...)` and `require_entitlement!`.
  - Plan upgrades use Mercado Pago Checkout Pro (`Billing::MercadoPagoCheckout`, `Billing::PlanActivator`) with `fidecard-plan-<store_id>-<plan_code>-<hex>` external references.
- **No Raw Card Data:** Never store PAN or CVV. Only PCI-safe tokens, Mercado Pago Dynamic QR, Transferencia, Express Wallet links, or Cash.

## 3. Gateway Parity & Offline Mock Mode
- **Zero-Network Dev/CI:** `MercadoPagoConfig.mock_mode?` and `arca_environment: "mock"` must allow full POS, billing checkout, and Factura C / Nota de Crédito C flows without external network calls.
- **Contract Parity:** Mock and Live adapters (`Payments::*` and `Fiscal::ArcaMockGateway` vs. `Fiscal::ArcaLiveGateway`) must keep identical public method signatures and return types, verified by `test/services/payments/gateway_contract_test.rb` and `test/services/fiscal/gateway_contract_test.rb`.

## 4. Testing Strategy (See `docs/TESTING_STRATEGY.md`)
- **Commands, Queries, Services & Jobs:** Every new command, query, service, or job must include unit tests in `test/commands/`, `test/queries/`, `test/services/`, or `test/jobs/`.
- **Controllers:** Keep `test/controllers/` focused on auth, tenant isolation, entitlement gates, and HTTP/JSON contracts.
- **Playwright E2E (`e2e/tests/`):** Reserve E2E specs for real browser behavior (Stimulus controllers, camera/EAN modal, QR SVG readability, horizontal overflow across iPhone/Android/Desktop).
- **Commands:**
  - Fast loop during development: `bin/test-fast` (`zeitwerk:check` + `rubocop` + `bin/rails test`).
  - Full pre-PR verification: `docker compose up -d --build && bin/ci` (adds `bundle-audit`, `brakeman`, and 3-device Playwright `bin/e2e`).

## 5. Git & Workspace Conventions
- Never push directly to `master`; create a feature branch and open a PR.
- Keep `master.zip` untracked and excluded from commits (`git add --all -- ':!master.zip'`).
- Update `docs/rfcs/` when deferred architectural items are implemented.
