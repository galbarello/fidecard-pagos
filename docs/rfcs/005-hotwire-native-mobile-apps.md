# RFC-005: Hotwire Native Mobile Apps (iOS & Android) for Merchants

- **Status:** Deferred (Post-Product-Market Fit)
- **Date:** 2026-12-23
- **Related:** [RFC-002: Post-PMF Tech Stack & Scaling Upgrades](./002-post-pmf-tech-stack-and-scaling-upgrades.md)
- **Decision:** Keep the **PWA** (`/instalar`, `/hola#descargar`, and per-card `/fidelidad/:code/manifest`) as the primary mobile distribution channel during pre-PMF pilots. Adopt **Hotwire Native** (37signals' Swift/Kotlin wrapper architecture for Rails + Hotwire) post-PMF when merchants need Play Store/App Store distribution, native barcode scanning, or Bluetooth ESC/POS thermal printers.

---

## 1. Why Hotwire Native Fits Fidecard Pagos
- **~90–95% Rails Code Reuse:** Existing Rails 8.1 + Hotwire (Turbo & Stimulus) + Tailwind views (`/cashier`, `/products`, `/sales`, `/fiscal`, `/billing`) render inside the native shell with no React Native/Flutter rewrite.
- **Instant Server Deploys:** UI, pricing, loyalty rules, and ARCA invoicing updates deploy from Rails without waiting on App Store or Google Play reviews.
- **Customer Loyalty Cards Stay PWA:** Shoppers on `/fidelidad/:code` should continue using the zero-friction per-card PWA manifest rather than downloading a native store app for a single neighborhood store.

---

## 2. Post-PMF Implementation Roadmap

### Phase 0 — Rails Preparation
- Add `hotwire_native_app?` helper in `ApplicationController` (`request.user_agent.to_s.match?(/Hotwire Native|Turbo Native/)`).
- Hide web-only sticky headers, bottom mobile nav, and `shared/_pwa_install_card` when `hotwire_native_app?` is true.
- Expose `GET /hotwire/path_configuration.json` with `modal` rules (`/new$`, `/edit$`, `/checkout`) and `default` push rules (`/cashier`, `/products`, `/sales`, `/fiscal`, `/billing`).

### Phase 1 — Thin Native Shells (iOS & Android)
- Build Swift (`HotwireNative` package) and Kotlin (`HotwireNative` library) merchant wrapper apps pointing at production Rails.
- Configure a native 4-tab bar (**Caja**, **Productos**, **Ventas**, **Fiscal**) and native pull-to-refresh.

### Phase 2 — Hardware & OS Bridge Components
- **Native EAN Barcode Scanner (`bridge--scanner`):** `AVFoundation` (iOS) / `MLKit` (Android) for sub-second low-light barcode scanning in `/cashier` and `/products`.
- **Bluetooth ESC/POS Thermal Printer (`bridge--printer`):** Print 58mm/80mm receipts and ARCA Factura C QR codes directly from `/orders/:id` and `/invoices/:id`.
- **Native Push Notifications (`APNs` / `FCM`):** Real-time alerts for Transferencia/QR confirmations and Monotributo threshold warnings.
