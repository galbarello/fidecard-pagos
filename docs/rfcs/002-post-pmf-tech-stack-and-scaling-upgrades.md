# RFC-002: Post-PMF Tech Stack Evaluation & Rails 8.1 Scaling Upgrades

- **Status:** Partially Implemented (Architecture, Solid Queue & ARCA Live; Infra Scaling Deferred Post-PMF)
- **Date:** 2026-12-20 (Updated 2026-12-23)
- **Decision:** **Keep Ruby on Rails 8.1 + Hotwire** — do **not** rewrite into Node.js/TypeScript, Elixir, Go, C#, or Rust. Revisit the staged Rails 8.1 infrastructure upgrades below once Product-Market Fit (PMF) and active store concurrency justify them.

---

## 1. Stack Evaluation Summary

Fidecard Pagos is an I/O-bound, multi-tenant transactional store POS (catalog, cashier, stock ledger, loyalty engine, Mercado Pago QR/Card, Transferencias). For this workload, delivery velocity and transactional integrity matter far more than raw CPU throughput:

| Stack | Fit Score | Summary |
| --- | :---: | --- |
| **Ruby on Rails 8.1 + Hotwire** *(Current)* | **9.0 / 10** | Highest feature velocity, zero-Node asset pipeline, Active Record `with_lock` ledger integrity, Solid Cable/Queue/Cache, Kamal deploy, and **Hotwire Native** path for iOS/Android hardware later without rewriting. |
| **Node.js / TypeScript** | **8.0 / 10** | Strong runner-up if building an offline-first React Native app from scratch, but rewriting a tested Rails 8.1 codebase yields zero customer value. |
| **Elixir / Phoenix (LiveView)** | **8.0 / 10** | Excellent real-time UX and concurrency, but smaller LATAM hiring pool and unnecessary rewrite cost when Rails Solid Cable + Turbo Streams covers real-time push. |
| **C# / .NET 9** | **7.5 / 10** | Solid enterprise typing and performance, but higher ceremony and no rewrite ROI for a lean POS SaaS. |
| **Go** | **6.5 / 10** | Great for small infrastructure sidecars (e.g., Litestream), too much boilerplate for CRUD-heavy loyalty/invoicing business logic. |
| **Rust** | **4.5 / 10** | Slowest iteration speed on rapidly changing store/tax/promo rules for zero user-facing benefit on an I/O-bound POS. |

---

## 2. Post-PMF Staged Upgrade Roadmap (On Rails 8.1)

Execute these stages incrementally as active store volume grows:

### Stage 1 — Runtime & Persistence Scaling
- **Ruby `4.0.6 → 4.0.10+` (`CVE-2026-132825`):** Bump `.ruby-version`, `.tool-versions`, and `Dockerfile`; remove `-x Ruby2Shell` from `config/ci.rb` so Brakeman runs 100% of checks.
- **Persistence:**
  - **1–30 active stores on 1 VPS:** Keep SQLite3 (WAL mode) + add **Litestream** sidecar in `compose.yaml` for continuous S3/Backblaze B2 replication.
  - **> 30–50 concurrent active stores / multi-node deploys:** Migrate Active Record adapter from `sqlite3` to **PostgreSQL (`pg`)** — zero model rewrites required.

### Stage 2 — Instant Real-Time Push (Solid Cable + Turbo Streams)
- Replace 3-second polling in `order_status_controller.js` with Rails 8 **Solid Cable** (zero Redis required) broadcasting `Turbo::StreamsChannel` updates from `Order#apply_payment_result!` so QR and `/pay/:token` receipts transition in `< 100ms` with lower phone battery usage.

### Stage 3 — Background Jobs (Solid Queue) & Electronic Invoicing
- **Solid Queue (`Payments::ReconcileWebhookJob`)** — **Implemented**: async Mercado Pago payment, QR order, and `fidecard-plan-*` subscription webhook reconciliation with polynomial retries.
- **AFIP / ARCA *Facturación Electrónica* (CAE)** — **Implemented**: `Fiscal::ArcaLiveGateway` (WSAA + WSFEv1), `Fiscal::ArcaMockGateway`, `Fiscal::MonotributoMonitor`, and Nota de Crédito C.
- **Remaining Post-PMF:** PDF receipt delivery and scheduled daily owner summaries / low-stock email/WhatsApp digests.

### Stage 4 — Offline-Resilient Cashier & Native Hardware (Hotwire Native)
- **Offline Cash-Sale Queue:** Cache `GET /products.json` in browser IndexedDB on `/cashier` so cashiers can continue scanning barcodes and ringing up Cash sales during store Wi-Fi/4G outages, syncing automatically on reconnect.
- **Native Hardware without a Rewrite:** Wrap the Rails 8.1 app in **Hotwire Native (iOS & Android)** when stores request Bluetooth ESC/POS thermal receipt printers or native NFC Tap to Pay SDKs.

---

## 3. Domain & Monetization Milestones Completed on Rails 8.1 (2026-12-21 → 2026-12-23)

Without leaving Rails 8.1 or adding ops spend, we completed:
- **CQRS & Domain Architecture:** Extracted `app/commands/orders/*` (`CreateAndCharge`, `ApplyPaymentResult`, `Cancel`, `ConfirmTransfer`, `RefreshStatus`), `app/queries/*` (`Sales::DailySummaryQuery`, `Fiscal::Rolling12mRevenueQuery`), and isolated service namespaces (`billing`, `fiscal`, `loyalty`, `payments`).
- **Pricing, Entitlements & Mercado Pago Billing:** Added `config/plans.yml` (`barrio` \$0, `comercio` \$14.900, `cooperativa` \$29.900), 30-day `comercio` trial with automatic `barrio` fallback, `Billing::Entitlements` enforcement, and `Billing::MercadoPagoCheckout` / `Billing::PlanActivator` (with offline mock checkout).
- **CQRS Testing Strategy & Fast Loop:** Documented in `docs/TESTING_STRATEGY.md` with `bin/test-fast` (~22s Minitest + RuboCop + Zeitwerk loop), gateway contract parity tests, and 66 Playwright E2E checks across iPhone, Android, and Desktop (`bin/ci`).
