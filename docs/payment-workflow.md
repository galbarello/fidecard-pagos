# Payment Workflow

**Fidecard Pagos** uses a pluggable `Payments::Gateway` adapter layer (`app/services/payments/`) supporting five modern, zero-card-storage payment modes across `/cashier` (cart checkout) and `/` (quick charge):

1. **Efectivo (`cash`)** — Instant cash checkout in `/cashier` with live *vuelto* (change) calculation and quick bill buttons.
2. **QR Interoperable (`mercado_pago_qr`)** — Mercado Pago unified Orders API (`POST /v1/orders`, `type: "qr"`, `mode: "dynamic"`), generating a BCRA Transferencias 3.0 EMVCo QR rendered inline as SVG via `rqrcode` (works with Mercado Pago, MODO, Ualá, Personal Pay, Naranja X, and bank apps).
3. **Transferencia (`transfer`)** — Direct bank/wallet transfer using the store's configured **Alias / CVU / CBU** (`Store#transfer_alias`, `Store#transfer_cvu`), with one-tap copy and **Compartir por WhatsApp**, confirmed by the merchant via `POST /orders/:id/confirm_transfer`.
4. **Apple Pay / Google Pay (`express_wallet` → `apple_pay` / `google_pay`)** — Generates a customer-scanned QR + WhatsApp link (`/pay/:token`, 15-min expiry) for one-tap wallet checkout (offline mock simulator included; live Stripe integration deferred in [RFC-001](rfcs/001-international-apple-google-pay-stripe.md)).
5. **Tarjeta MP (`mercado_pago`)** — Mercado Pago Card Payment Brick (`MercadoPago.js v2`) client-side tokenization + Payments API (`POST /v1/payments`).

In `test` (and `development` without credentials, or whenever `MERCADO_PAGO_MOCK=true`), Mercado Pago and Express Wallet flows route to offline mock gateways for 100% network-free, zero-cost testing.

---

## Transaction State Machine

```mermaid
stateDiagram-v2
    [*] --> FormReady: GET / or GET /cashier
    FormReady --> ApprovedReceipt: POST /orders (cash)
    FormReady --> QrDisplayed: POST /orders (mercado_pago_qr)
    FormReady --> TransferPending: POST /orders (transfer)
    FormReady --> WalletQrDisplayed: POST /orders (express_wallet)
    FormReady --> CallingMP: POST /orders (mercado_pago)
    QrDisplayed --> ApprovedReceipt: Webhook / Poll -> approved (deducts stock once)
    QrDisplayed --> FailureReceipt: Webhook / Poll -> rejected or expired
    QrDisplayed --> Cancelled: POST /orders/:id/cancel
    TransferPending --> ApprovedReceipt: POST /orders/:id/confirm_transfer (deducts stock once)
    TransferPending --> Cancelled: POST /orders/:id/cancel
    WalletQrDisplayed --> ApprovedReceipt: POST /pay/:token/confirm -> approved (deducts stock once)
    WalletQrDisplayed --> Cancelled: POST /orders/:id/cancel
    CallingMP --> ApprovedReceipt: status == approved (deducts stock once)
    CallingMP --> PendingReceipt: status == in_process
    CallingMP --> FailureReceipt: status == rejected
    PendingReceipt --> ApprovedReceipt: Webhook / Poll -> approved
    PendingReceipt --> FailureReceipt: Webhook / Poll -> rejected
```

---

## Stock Deduction Guarantee

Every cart order (`order_items`) calls `Order#deduct_stock_once!` automatically inside `Order#apply_payment_result!` **only when `result.status == "approved"`**:
- Pending QR, Transferencia, and Express Wallet orders do **not** deduct stock until payment is confirmed.
- `deduct_stock_once!` acquires a row lock (`order.with_lock`) and checks `stock_deducted_at`, preventing double-deduction from duplicate webhooks, polling, or repeated clicks.
- Sales at `0` / negative stock are allowed with a visible warning in `/cashier` and recorded accurately in `stock_movements`.

---

## Offline Mock Mode & Webhooks

See [Mercado Pago Setup & Offline Mocking](mercado-pago-setup.md) for:
- How `MERCADO_PAGO_MOCK=true` simulates QR scans (`POST /orders/:id/simulate`), Card Brick outcomes (`MOCK_APPROVED`, `MOCK_PENDING`, `MOCK_REJECTED`, `MOCK_BAD_CVV`), and `/pay/:token` Apple/Google Pay confirmations.
- How to set up a Mercado Pago Developer account, Test Users, Store/POS (`bin/rails mercado_pago:setup_pos`), and HMAC-SHA256 webhooks.
