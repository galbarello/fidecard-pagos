# Launch Readiness & Operational Gaps Plan (Pre-Live Pilots)

- **Date:** 2026-12-27
- **Goal:** Close the remaining legal, operational, and deployment-readiness gaps identified before onboarding live paying Argentine merchants.

---

## Scope & Recommended PR Breakdown

### PR A — Terms & Conditions (`/terminos`) + Plan Expiry / Renewal Banner
1. **Legal Terms Page (`GET /terminos`, `LandingController#terms`):**
   - Argentine Spanish (`es-AR`) Terms of Service covering: SaaS scope, ARCA fiscal responsibility disclaimer (*"verificá categorías y topes con tu contador"*), direct payment settlement (Cash / Transferencia / Mercado Pago), acceptable use, and jurisdiction (República Argentina).
   - Linked from `/hola` footer, `/signup`, `/privacidad`, and `/billing`.
2. **Subscription Expiry Warning & Renewal Flow (`Billing::Entitlements` + UI):**
   - Add `plan_expiring_soon?(days: 5)` and `plan_days_remaining` to `Billing::Entitlements`.
   - Show a non-intrusive warning banner in `layouts/application.html.erb` / `/billing` when a paid plan (`comercio` / `cooperativa`) is within 5 days of `plan_expires_at`, with a 1-tap **"Renovar con Mercado Pago"** CTA.

### PR B — Multi-User Cashier Management (`owner` → `cashier` Logins)
1. **Owner-Only Cashier CRUD (`CashiersController` / `app/views/cashiers/`):**
   - `User::ROLES` already supports `owner` and `cashier`. Add a clean UI under `/user/edit` → **"Cajeros del comercio"** so an `owner` can create, disable/anonymize, or reset passwords for `cashier` logins without sharing the owner password.
   - Gate `fiscal`, `billing`, `loyalty` settings, and `close_account` strictly to `owner?` (`require_owner!`).
   - Add `cashier_management` entitlement check (e.g., 1 cashier on `barrio`, unlimited/multiple on `comercio`/`cooperativa`).

### PR C — 58mm / 80mm Thermal Receipt & *Comanda* Print Mode
1. **Thermal Ticket Layout (`/orders/:id/thermal` & `/invoices/:id/thermal`):**
   - Dedicated `@media print` 58mm/80mm narrow-column ticket template (`max-w-[300px]`, monospace totals, QR SVG, and optional `rawbt:` intent link on Android for Bluetooth thermal printers without needing Hotwire Native).

### PR D — Production Ops, Litestream SQLite Backups & Ruby 4.0.10+ Upgrade
1. **Runtime Security Upgrade:** Bump Ruby `4.0.6 → 4.0.10+` (`.ruby-version`, `.tool-versions`, `Dockerfile`) and remove `-x Ruby2Shell` from `config/ci.rb`.
2. **Litestream Sidecar (`compose.yaml` / `config/deploy.yml`):** Add continuous SQLite WAL replication to S3 / Backblaze B2 / Cloudflare R2.
3. **Live Smoke Checklist (`docs/production-launch-checklist.md`):** HTTPS domain setup (for camera EAN & PWA), Mercado Pago live webhook verification, and ARCA *Homologación* end-to-end test with a real CUIT + `.crt`.

---

## Verification Plan (Per PR)
- **Unit & Controller Tests:** `Billing::EntitlementsTest`, `CashiersControllerTest` (owner-only gate + tenant isolation), `LandingControllerTest` (`/terminos`).
- **Playwright E2E:** 3-device checks (iPhone, Android, Desktop) for `/terminos`, cashier creation/login, and thermal print view.
- **CI Gate:** `docker compose up -d --build && bin/ci` (`ci/local-bin-ci`).
