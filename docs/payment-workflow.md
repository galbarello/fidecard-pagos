# Payment Workflow

**Fidecard Pagos** uses a pluggable `Payments::Gateway` adapter layer (`app/services/payments/`) supporting three payment modes selectable from the POS screen (`/` → `OrdersController#new`):

1. **QR Interoperable (`mercado_pago_qr`)** — Mercado Pago unified Orders API (`POST /v1/orders`, `type: "qr"`, `mode: "dynamic"`), rendered inline as SVG via `rqrcode`.
2. **Tarjeta MP (`mercado_pago`)** — Mercado Pago Card Payment Brick (`MercadoPago.js v2`) client-side tokenization + Payments API (`POST /v1/payments`).
3. **Tarjeta Local (`paypal`)** — Legacy ActiveMerchant gateway (`PaypalGateway` / `BogusGateway` in test) with `Validar` card lookup.

In `test` (and `development` without credentials, or whenever `MERCADO_PAGO_MOCK=true`), both Mercado Pago modes automatically route to **`Payments::MercadoPagoMockGateway`** for 100% offline, zero-cost execution.

---

## Transaction State Machine

```mermaid
stateDiagram-v2
    [*] --> FormReady: GET / (OrdersController#new)
    FormReady --> QrDisplayed: POST /orders (mercado_pago_qr)
    QrDisplayed --> ApprovedReceipt: Webhook / Poll -> approved
    QrDisplayed --> FailureReceipt: Webhook / Poll -> rejected or expired
    QrDisplayed --> Cancelled: POST /orders/:id/cancel
    FormReady --> CallingGateway: POST /orders (mercado_pago or paypal)
    CallingGateway --> ApprovedReceipt: status == approved
    CallingGateway --> PendingReceipt: status == in_process
    CallingGateway --> FailureReceipt: status == rejected
    PendingReceipt --> ApprovedReceipt: Webhook / Poll -> approved
    PendingReceipt --> FailureReceipt: Webhook / Poll -> rejected
    ApprovedReceipt --> FormReady: Nueva Compra (GET /)
    FailureReceipt --> FormReady: Nueva Compra (GET /)
```

---

## 1. Mercado Pago Dynamic QR (`mercado_pago_qr`)

1. Merchant enters amount (decimals supported) and optional description, then taps **Generar Código QR**.
2. `OrdersController#create` saves the `Order` with a UUID `external_reference` and calls `Order#purchase`.
3. `Payments::MercadoPagoQrGateway` calls `POST https://api.mercadopago.com/v1/orders` with `X-Idempotency-Key: order.external_reference`, `type: "qr"`, `config.qr.mode: "dynamic"`, and `external_pos_id: MercadoPagoConfig.pos_id`.
4. The returned `external_order_id` (`ORD...`) and EMVCo `qr_data` string are saved on the `Order`, and the user is redirected to `GET /orders/:id` (`orders/qr.html.erb`), which renders `Order#qr_svg`.
5. `order_status_controller.js` polls `GET /orders/:id/status` every 3 seconds while `Webhooks::MercadoPagoController` listens for HMAC-SHA256 verified `order` notifications (`POST /webhooks/mercado_pago`).
6. Once approved, the terminal automatically navigates via Turbo to the LCD receipt (`orders/success.html.erb`). Merchants can also cancel an active QR via `POST /orders/:id/cancel`.

---

## 2. Mercado Pago Card Payment Brick (`mercado_pago`)

1. In real mode, `mercado_pago_controller.js` loads `https://sdk.mercadopago.com/js/v2` and mounts the Card Payment Brick. Card number and CVV are tokenized directly in the browser (never hitting Rails).
2. On submit, the Brick sends `card_token`, `payment_method_id`, `issuer_id`, `installments` (`finana`), and `payer_email` as JSON to `POST /orders` with `X-CSRF-Token`.
3. `Payments::MercadoPagoGateway` submits `POST /v1/payments` via `mercadopago-sdk` with `X-Idempotency-Key: order.external_reference`.
4. Depending on Mercado Pago's response (`approved`, `in_process`, `rejected`), the POS displays `orders/success`, `orders/pending`, or `orders/failure`.

---

## 3. Legacy ActiveMerchant Card Flow (`paypal`)

1. Merchant switches to the **Tarjeta Local** tab.
2. Entering a card number and tapping **Validar** (`POST /orders`, `commit=Validar`) looks up `Card.find_by(card_number: ...)` and swaps `<turbo-frame id="pos_terminal">` with auto-populated cardholder fields.
3. Tapping **Procesar** calls `Payments::ActiveMerchantGateway` (`::GATEWAY.purchase`), persists an `OrderTransaction`, and renders `orders/success` or `orders/failure`.

---

## 4. Offline Mock Mode & Webhooks

See [Mercado Pago Setup & Offline Mocking](mercado-pago-setup.md) for:
- How `MERCADO_PAGO_MOCK=true` simulates QR scans (`POST /orders/:id/simulate`) and Card Brick outcomes (`MOCK_APPROVED`, `MOCK_PENDING`, `MOCK_REJECTED`, `MOCK_BAD_CVV`) without external network calls.
- How to set up a Mercado Pago Developer account, Test Users, Store/POS (`bin/rails mercado_pago:setup_pos`), and HMAC-SHA256 webhooks.
