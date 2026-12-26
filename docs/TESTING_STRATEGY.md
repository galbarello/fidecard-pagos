# Fidecard Pagos — CQRS & Domain Testing Strategy

This document defines the testing pyramid, layer responsibilities, gateway contract rules, and CI workflows for **Fidecard Pagos**.

## 1. Testing Pyramid & Layer Responsibilities

| Layer | Directory | Purpose | Speed Target |
| :--- | :--- | :--- | :--- |
| **Domain Commands** | `test/commands/` | State transitions, idempotency, side effects (stock, loyalty points, transactions) | < 1s |
| **Domain Queries** | `test/queries/` | SQL aggregations, date/rolling-12m boundaries, multi-tenant `store_id` isolation | < 1s |
| **Domain Services** | `test/services/` | Entitlements, loyalty math, Monotributo alerts, billing checkout, gateway contracts | < 2s |
| **Background Jobs** | `test/jobs/` | Async webhook reconciliation (`Order` & `fidecard-plan-*` billing), retries, malformed payloads | < 1s |
| **Models & Presenters** | `test/models/`, `test/presenters/` | Validations, scopes, associations, QR/UI formatting | < 1s |
| **Thin Controllers** | `test/controllers/` | Auth (`login_required`), tenant scoping (`current_store`), entitlement gates (`require_entitlement!`), HTTP status/JSON/flash | ~ 3–5s |
| **Playwright E2E** | `e2e/tests/` | Real browser journeys across iPhone (WebKit), Android (Chromium), Desktop Chrome (camera/EAN, QR, Stimulus, overflow) | ~ 1m45s |

### Rules for Each Layer
1. **Commands (`app/commands/`)**: Every command (`CreateAndCharge`, `ApplyPaymentResult`, `Cancel`, `ConfirmTransfer`, `RefreshStatus`) must have unit tests covering happy paths, invalid-state guards (e.g., `return false unless order.transfer_active?`), and **idempotency**.
2. **Queries (`app/queries/`)**: Test SQL boundary conditions (`beginning_of_month..end_of_month`, rolling 12-month windows, cancelled/credit-note deductions) and verify Store A never leaks into Store B.
3. **Gateway Contract Parity**: Mock and Live adapters (`Payments::MercadoPagoMockGateway` vs. `Payments::MercadoPagoGateway`/`MercadoPagoQrGateway`; `Fiscal::ArcaMockGateway` vs. `Fiscal::ArcaLiveGateway`) must satisfy shared contract tests so offline CI never drifts from live SDK signatures.
4. **Controllers (`test/controllers/`)**: Keep controller tests thin. Do **not** duplicate complex loyalty/fiscal/billing math in controller tests when a Command/Service test already covers it; test HTTP adapter concerns (auth, tenant isolation, `require_entitlement!`, redirect/JSON).
5. **Playwright E2E (`e2e/tests/`)**: Reserve E2E specs for browser-only behavior (Stimulus controllers, camera/EAN scanner modals, QR SVG readability, horizontal overflow checks, and end-to-end checkout/upgrade flows).

---

## 2. Running Tests Locally

### Fast Domain & Unit Loop (`bin/test-fast`)
Use during active development before committing:
```bash
bin/test-fast
```
Runs:
1. `bin/rails zeitwerk:check`
2. `bundle exec rubocop`
3. `bin/rails test` (all Minitest commands, queries, services, jobs, models, and controllers)

### Full CI Suite & PR Gate (`bin/ci`)
Required before opening or merging a Pull Request (after `docker compose up -d --build` when app/view/asset code changes):
```bash
bin/ci
```
Runs `zeitwerk:check`, `rubocop`, `bundle-audit`, `brakeman`, `bin/rails test`, and `bin/e2e` (Playwright across iPhone, Android, and Desktop). When run on a clean commit with `gh` authenticated, `bin/ci` posts the required **`ci/local-bin-ci`** GitHub commit status so `master` branch protection allows the PR to merge.
