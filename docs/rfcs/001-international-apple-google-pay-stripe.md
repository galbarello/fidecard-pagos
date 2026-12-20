# RFC-001: International Expansion — Live Apple Pay & Google Pay via Stripe

- **Status:** Deferred (Next Phase — International Expansion)
- **Date:** 2026-12-20
- **Phase 1 Scope (Complete for Argentina / ARS):** Cash (*Efectivo* + *vuelto*), **Mercado Pago Interoperable Dynamic QR** (Mercado Pago, MODO, Ualá, Bancos), **Mercado Pago Card Payment Brick** (PCI-safe tokenization), and the foundational `/pay/:token` Express Checkout Link + WhatsApp Share + Offline Mock Simulator (merged in PR #31).

---

## 1. Context & Motivation

For **Phase 1 (Argentina / ARS)**, merchants can already accept every major local payment rail using:
- **Cash** (`/cashier` with live *vuelto* calculator)
- **Interoperable Dynamic QR** (Mercado Pago Orders API `/v1/orders` — works with Mercado Pago, MODO, Ualá, and bank apps)
- **Tokenized Cards** (Mercado Pago Card Payment Brick `/v1/payments` — zero raw card storage)

When expanding Fidecard Pagos internationally (USD, EUR, MXN, BRL, etc.) or serving foreign tourists paying with Apple Pay / Google Pay, a **Hybrid Gateway** adding **Stripe** for Express Wallets complements Mercado Pago without disrupting Argentina ARS operations.

---

## 2. What Is Already Built (Phase 1 Foundation)

Merged in **PR #31**:
- `orders.public_token` (unique, unguessable) and `orders.expires_at` (15-minute expiry).
- `Order::WALLET_PROVIDERS` (`express_wallet`, `apple_pay`, `google_pay`).
- Unauthenticated, rate-limited customer checkout at `GET /pay/:token` and `POST /pay/:token/confirm` (`Public::CheckoutsController`).
- Merchant screen (`app/views/orders/wallet_qr.html.erb`) with customer-scan SVG QR, **Compartir por WhatsApp** (`https://wa.me/?text=...`), **Copiar link de pago**, and live status polling (`order_status_controller.js`).
- Daily Register (`/sales`) breakdown rows for **Apple Pay** and **Google Pay**.
- Idempotent stock deduction (`Order#deduct_stock_once!`) upon payment approval.

---

## 3. Deferred Work for International Phase (Stripe Integration)

### 3.1 Configuration & Domain Verification
- Add `gem "stripe"` to `Gemfile` and `config/initializers/stripe.rb` reading:
  - `STRIPE_PUBLISHABLE_KEY`
  - `STRIPE_SECRET_KEY`
  - `STRIPE_WEBHOOK_SECRET`
  - `APPLE_PAY_DOMAIN_ASSOCIATION`
- Serve Apple's domain verification file over HTTPS:
  - `GET /.well-known/apple-developer-merchantid-domain-association` -> `Public::WellKnownController#apple_pay` returning `ENV["APPLE_PAY_DOMAIN_ASSOCIATION"]` as `text/plain`.

### 3.2 Backend PaymentIntent & Webhook Reconciliation
- Create `Payments::StripeExpressGateway`:
  - `purchase(order)` creates a Stripe `PaymentIntent` (`amount: order.price_in_cents`, `currency: order.store.currency.downcase`, `automatic_payment_methods: { enabled: true }`, `metadata: { order_id: order.id, store_id: order.store_id, external_reference: order.external_reference }`) and stores `client_secret` / `payment_intent_id` (`external_order_id`).
- Add `POST /webhooks/stripe` (`Webhooks::StripeController#create`):
  - Rate-limited, verifies `Stripe-Signature` via `Stripe::Webhook.construct_event`.
  - Handles `payment_intent.succeeded` (resolving wallet type `apple_pay` vs `google_pay` from `charges.data[0].payment_method_details.card.wallet.type`) and `payment_intent.payment_failed`.
  - Delegates to existing `Order#apply_payment_result!` -> automatic `Order#deduct_stock_once!`.

### 3.3 Frontend Express Checkout Element
- Add `app/javascript/controllers/stripe_wallet_controller.js` loaded on `app/views/public/checkouts/show.html.erb` when `!MercadoPagoConfig.mock_mode? && StripeConfig.configured?`.
- Mounts Stripe's `expressCheckout` element (`applePay: "auto"`, `googlePay: "auto"`) — renders **Apple Pay** natively on iOS/macOS Safari and **Google Pay** natively on Android/Desktop Chrome with zero PCI scope.

### 3.4 Multi-Currency Store Settings
- Expose `Store#currency` selector (`ARS`, `USD`, `EUR`, `BRL`, `MXN`) in merchant store settings so ARS stores default to Mercado Pago QR and international stores enable Stripe Express Checkout.

---

## 4. Non-Goals (For Web/PWA)
- **Direct NFC Tap to Pay on the merchant's phone:** Browser PWAs cannot access hardware EMV NFC readers (restricted by Apple and Google to native SoftPOS SDKs). If needed in a later phase, integrate via native deep-link handoff to **Mercado Pago Point Tap** or **Stripe Terminal**.
