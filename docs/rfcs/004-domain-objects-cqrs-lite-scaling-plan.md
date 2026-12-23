# RFC-004: Phased Migration to Rails Domain Objects & CQRS-Lite (Zero Extra Ops Spend)

- **Status:** Proposed (Ready for Phased Execution)
- **Date:** 2026-12-23
- **Constraint:** **\$0/month additional infrastructure cost** — all improvements must run within the existing single-VPS / Docker Compose / SQLite 3 / Puma (`3` threads) footprint while preparing clean seams for **Multi-Monotributista Coops**, **Dynamic Pricing**, and **Agentic Shopping**.

---

## 1. Baseline & Audit Summary

At the time of this audit, the application is compact and healthy (`4,415` Ruby LOC in `app/`, `3,955` ERB LOC, `15` tables, `47` indexes), with zero Redis or external worker dependencies. However, inspecting the hot paths reveals four concrete bottlenecks that will degrade latency and concurrency long before CPU or RAM are exhausted:

| # | Bottleneck | Current Location | Impact Under Growth |
| :---: | :--- | :--- | :--- |
| **1** | **SQLite write-lock held across network I/O** | `Fiscal::ArcaLiveGateway#authorize!`, `Fiscal::WsaaClient#authenticate!` | `issuer.with_lock` stays open during 20–25s HTTPS SOAP calls (`WSAA` / `WSFEv1`), blocking **every store's writes** on the same SQLite database (`timeout: 5000`). |
| **2** | **In-memory read aggregation on `/sales`** | `SalesController#index` (`orders_scope.to_a`) | Loads *every* daily order, `order_items`, `user`, `customer`, and `invoices` into Ruby memory to sum KPIs and payment breakdowns instead of using SQL `SUM` / `GROUP BY`. |
| **3** | **`Order` God-Model & callback coupling (`312` LOC)** | `app/models/order.rb` (`before_validation` + gateway + stock + loyalty + QR SVG) | `compute_amount_from_items` and `apply_loyalty_calculation` run implicitly on validation; `Order` mixes persistence, external gateways, nested locks (`order.with_lock` → `customer.with_lock` / `product.with_lock`), and SVG rendering. |
| **4** | **Repeated sync scans, QR rendering & polling** | `Fiscal::MonotributoMonitor`, `RQRCode` in models, `order_status_controller.js`, `Webhooks::MercadoPagoController` | 365-day `SUM` queries and SVG generation repeat on every page view; 3s HTTP polling and inline webhook API fetches tie up Puma's 3 threads. |

---

## 2. Architectural Decision: Domain Objects + CQRS-Lite (Not Full Event Sourcing)

| Approach | Fit for Fidecard Pagos | Decision |
| --- | :--- | :---: |
| **Full Event-Sourced CQRS** (Event store, separate read/write DBs, Kafka/projections) | High operational overhead, eventual-consistency bugs for POS stock, loyalty balances, and sequential ARCA `cbte_nro` numbering. | **Reject** |
| **Modular Rails Domain Objects + CQRS-Lite** (Explicit Command objects for writes, SQL Query/Rollup objects for reads, Rails 8 `Solid*` stack) | Zero new infrastructure cost, keeps strong ACID consistency where money/stock/ARCA require it, and decouples read dashboards from write transactions. | **Adopt** |

### Target Code Structure

```text
app/
├── commands/           # Write side (Domain Commands, explicit transactions, zero AR callbacks)
│   ├── orders/         # CreateAndCharge, ApplyPaymentResult, ConfirmTransfer, Cancel
│   └── invoices/       # EmitFactura, EmitCreditNote
├── queries/            # Read side (CQRS-lite SQL aggregates & projections)
│   ├── sales/          # DailySummaryQuery
│   └── fiscal/         # Rolling12mRevenueQuery
├── presenters/         # QR SVG / display formatting (removes RQRCode from AR models)
├── models/             # Thin Active Record persistence, associations, & state predicates
└── services/           # Pure calculators (Loyalty::Calculator) & external gateways
```

---

## 3. Phased Implementation Plan

Each phase ships as an independent, backward-compatible PR passing full local `bin/ci` (Zeitwerk, RuboCop, Bundler-Audit, Brakeman, Minitest, and 3-device Playwright E2E).

### Phase 1 — Eliminate SQLite Lock-Around-Network-I/O *(Critical Reliability Fix)*
- **Goal:** Never hold a SQLite write lock or DB transaction open while calling external HTTPS/SOAP APIs.
- **Changes:**
  - **`Fiscal::WsaaClient#authenticate!`:** Check cached TA without locking; perform `loginCms` HTTP POST outside any transaction; acquire `issuer.with_lock` only for the sub-millisecond `update!` saving the new TA.
  - **`Fiscal::ArcaLiveGateway#authorize!`:** Perform `WSAA` auth + `FECompUltimoAutorizado` + `FECAESolicitar` outside `with_lock` (or guard duplicate emission per order via a short pre-claim state / unique index), then persist the authorized `Invoice` in a brief atomic transaction.
  - **`Order`:** Ensure `MercadoPagoGateway` / `MercadoPagoQrGateway` HTTP calls happen outside DB transactions (keep `apply_payment_result!` fast and idempotent).
- **Success Metric:** Slow external API responses (2–20s) cause **zero** `SQLite3::BusyException` errors across concurrent stores.

### Phase 2 — CQRS-Lite Read Queries for `/sales` & `/fiscal`
- **Goal:** Replace Ruby `to_a` array loading and repeated full-year scans with single-pass SQL aggregates.
- **Changes:**
  - Extract **`Sales::DailySummaryQuery`** (`app/queries/sales/daily_summary_query.rb`) using SQL `SUM` / `COUNT` grouped by `payment_provider` and a `JOIN order_items` query for `@items_sold_count`, leaving `SalesController#index` to load *only* the paginated page of orders (`@orders`).
  - Extract **`Fiscal::Rolling12mRevenueQuery`** (`app/queries/fiscal/rolling_12m_revenue_query.rb`) combining `facturas` and `credit_notes` into a single conditional-`SUM` SQL query instead of two separate queries.
- **Success Metric:** `/sales` memory usage stays `O(page_size)` instead of `O(daily_orders)`.

### Phase 3 — Extract `Order` Domain Commands & Remove `before_validation` Business Callbacks
- **Goal:** Shrink `Order` from `312` LOC to a clean ~120-LOC persistence/state model and make checkout & payment transitions explicit, composable commands.
- **Changes:**
  - Extract **`Orders::CreateAndCharge`** (`app/commands/orders/create_and_charge.rb`) to explicitly:
    1. Resolve catalog items & prices (and future **Dynamic Pricing** rules).
    2. Run `Loyalty::Calculator` once explicitly (instead of `before_validation :apply_loyalty_calculation`).
    3. Persist `Order` + `OrderItem`s, then call the payment gateway and **`Orders::ApplyPaymentResult`**.
  - Extract **`Orders::ApplyPaymentResult`**, **`Orders::ConfirmTransfer`**, and **`Orders::Cancel`** to orchestrate transaction logging, `StockMovement.record!`, and `LoyaltyTransaction.record!` with consistent lock ordering (`Order` → `Product` → `Customer`).
  - Move `qr_svg` / `checkout_qr_svg` / `arca_qr_svg` / `loyalty_qr_svg` out of models into `QrPresenter` (or view helper).
- **Success Metric:** New **Coop** split-billing and **Dynamic Pricing** rules plug into `Orders::CreateAndCharge` without touching `Order` callbacks.

### Phase 4 — Zero-Cost Caching & Materialized Read Projections (`Solid Cache`)
- **Goal:** Eliminate redundant computation on hot reads using SQLite-backed `solid_cache` (`$0` ops).
- **Changes:**
  - Add `solid_cache` to `Gemfile` and configure `config.cache_store = :solid_cache_store` in `production.rb`.
  - Cache `Fiscal::Rolling12mRevenueQuery` per `(store_id, fiscal_issuer_id)` with cache invalidation on `Invoice` creation.
  - Cache rendered `RQRCode` SVGs keyed by content digest / `public_token`.
  - *(Optional when >50 stores)* Add `daily_store_metrics` rollup table updated transactionally inside `Orders::ApplyPaymentResult` for instant multi-day / monthly owner dashboards.
- **Success Metric:** Sub-10ms response times on `/sales`, `/fiscal`, and `/orders/:id` under load.

### Phase 5 — Async Jobs & Real-Time Push on Same VPS (`Solid Queue` + `Solid Cable`)
- **Goal:** Free Puma's 3 threads from polling and webhook API waits with zero Redis/worker container spend.
- **Changes:**
  - Add `solid_queue` (`SOLID_QUEUE_IN_PUMA=true` in single-VPS `Dockerfile` / `compose.yaml`) for:
    - Async Mercado Pago webhook reconciliation (`Webhooks::MercadoPagoController` verifies HMAC-SHA256, returns `200 OK` immediately, and enqueues `Payments::ReconcileWebhookJob`).
    - Async ARCA retry / `FECompConsultar` timeout recovery.
    - Scheduled nightly cleanup / daily summary jobs.
  - Add `solid_cable` (SQLite-backed Action Cable) to broadcast `Turbo::StreamsChannel` updates from `Orders::ApplyPaymentResult`, replacing 3-second polling in `order_status_controller.js`.
- **Success Metric:** `< 100ms` live receipt updates on QR and `/pay/:token` screens and instant `200 OK` webhook ingestion.

---

## 4. When to Move Beyond Single-Node SQLite

Keep SQLite + Litestream (per [RFC-002](002-post-pmf-tech-stack-and-scaling-upgrades.md)) until sustained concurrent write throughput exceeds what one VPS + Phases 1–5 handle (~100+ active stores). Because Phases 2–5 use standard Active Record queries, explicit Commands, and `Solid*` adapters, switching `sqlite3` → `pg` later requires **zero application architecture rewrites**.
