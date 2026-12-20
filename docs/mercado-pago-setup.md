# Mercado Pago Setup, Development Requirements & Offline Mocking

Fidecard Pagos supports **Mercado Pago Interoperable Dynamic QR** (`mercado_pago_qr`, compatible in Argentina with **Mercado Pago, MODO, Ualá, and bank apps** via BCRA Transferencias 3.0) and **Mercado Pago Card Payment Brick** (`mercado_pago`), alongside a complete **offline mocking infrastructure** so developers and CI can run every flow with zero network calls and zero transaction costs.

---

## 1. Offline Mocking Infrastructure (Zero Network / Zero Cost)

You do **not** need a Mercado Pago account, internet access, or sandbox credentials to develop, demo, or run automated tests.

### When Mock Mode Is Active (`MercadoPagoConfig.mock_mode?`)

| Environment | Default Behavior | Override |
| --- | --- | --- |
| `test` | **Enabled automatically** | `MERCADO_PAGO_MOCK=false` |
| `development` | **Enabled automatically** when `MERCADO_PAGO_ACCESS_TOKEN` is blank | `MERCADO_PAGO_MOCK=true` or `false` |
| `production` | **Disabled** (requires real credentials) | `MERCADO_PAGO_MOCK=true` for staging/demo containers |

### What Mock Mode Simulates

1. **Dynamic QR (`QR Interoperable` tab):**
   - `Payments::MercadoPagoMockGateway` generates an offline `ORD-MOCK-*` order ID and an EMVCo-formatted QR payload rendered locally as an inline SVG via `rqrcode`.
   - The QR screen (`orders/qr.html.erb`) displays a **Simulador Offline** toolbar with one-click buttons (`Simular Aprobado`, `Simular Pendiente`, `Simular Rechazado`) that call `POST /orders/:id/simulate` (strictly disabled with `403 Forbidden` outside mock mode).
   - Live status polling (`GET /orders/:id/status`) and `Cancelar QR` (`POST /orders/:id/cancel`) run completely offline.

2. **Card Payment (`Tarjeta MP` tab):**
   - Renders a local mock card form without loading `https://sdk.mercadopago.com/js/v2`.
   - Includes deterministic token presets:
     - `MOCK_APPROVED` → `approved` (`accredited`)
     - `MOCK_PENDING` → `in_process` (`pending_contingency`)
     - `MOCK_REJECTED` → `rejected` (`cc_rejected_insufficient_amount`)
     - `MOCK_BAD_CVV` → `rejected` (`cc_rejected_bad_filled_security_code`)

3. **Signed Webhooks:**
   - Default mock webhook secret is `"mock_webhook_secret"`.
   - `Payments::MercadoPagoWebhookVerifier.sign(data_id:, request_id:, secret:)` generates valid HMAC-SHA256 `X-Signature` headers so you can test `POST /webhooks/mercado_pago` locally or in Minitest with zero external calls.

---

## 2. Mercado Pago Account & Development Requirements (Sandbox & Production)

When you are ready to connect to Mercado Pago's real sandbox or production infrastructure, complete the following prerequisites:

### Account Type: Personal vs. Cuenta Negocio

- **Development & Sandbox Testing:** You **can** sign into [Mercado Pago Developers](https://www.mercadopago.com.ar/developers) with a **personal account**, create an application, and create **Test Users** (seller + buyer) at no cost.
- **Production & Dynamic QR:** Converting/enabling **Cuenta Negocio** (free in the Mercado Pago app/web by completing your business/tax profile) is strongly recommended. It unlocks **Sucursales y Cajas (Stores & POS)**, installment plans, merchant reporting, and commercial QR acceptance.
- **Self-payment restriction:** Mercado Pago does **not** allow paying yourself with the same account. Always test with **two separate Test Users** (1 Test Seller + 1 Test Buyer).

### Step-by-Step Setup Checklist

1. **Create an Application in Mercado Pago Developers**
   - Go to **Tus integraciones → Crear aplicación**.
   - Enable **Pagos presenciales (Código QR)** and/or **Pagos online (Checkout API)**.
   - Copy your credentials (Test credentials first, then Production credentials after activating your business):
     - `MERCADO_PAGO_PUBLIC_KEY` (frontend Card Payment Brick)
     - `MERCADO_PAGO_ACCESS_TOKEN` (backend API requests)

2. **Create Test Seller & Test Buyer Accounts (for Sandbox)**
   - In **Tus integraciones → Cuentas de prueba**, create:
     - **Seller test user:** Sign in with this account to get its Test `Public Key`, Test `Access Token`, and create its Store + POS.
     - **Buyer test user:** Use this account (or official Mercado Pago test cards) to scan QR codes or pay in the Card Payment Brick without moving real money.

3. **Create a Store (*Sucursal*) and POS (*Caja*) — Required for Dynamic QR**
   - Either create them in the Mercado Pago dashboard (**Tu negocio → Locales y cajas**) or run the included Rake task using your seller Access Token:
     ```bash
     MERCADO_PAGO_ACCESS_TOKEN="APP_USR-..." bin/rails mercado_pago:setup_pos
     ```
   - Optional overrides: `STORE_NAME`, `EXTERNAL_STORE_ID`, `POS_NAME`, `EXTERNAL_POS_ID`, `STORE_STREET_NAME`, `STORE_STREET_NUMBER`, `STORE_CITY`, `STORE_STATE`, `STORE_LAT`, `STORE_LNG`.
   - Copy the printed `MERCADO_PAGO_POS_ID` into `.env`.

4. **Configure Webhooks (HTTPS Required)**
   - In **Tus integraciones → Tu app → Webhooks**:
     - **URL:** `https://<your-public-domain>/webhooks/mercado_pago` (in local dev, expose port `3000` with `ngrok` or Cloudflare Tunnel).
     - **Events:** Subscribe to **`payment`** (Card Brick) and **`order`** (Dynamic QR).
   - Copy the **Clave secreta** (Webhook Secret) into `MERCADO_PAGO_WEBHOOK_SECRET`.

5. **Configure Environment Variables**
   ```bash
   MERCADO_PAGO_MOCK=false
   MERCADO_PAGO_PUBLIC_KEY=APP_USR-...
   MERCADO_PAGO_ACCESS_TOKEN=APP_USR-...
   MERCADO_PAGO_POS_ID=SUC001POS01
   MERCADO_PAGO_WEBHOOK_SECRET=your_webhook_secret
   MERCADO_PAGO_LOCALE=es-AR
   MERCADO_PAGO_NOTIFICATION_URL=https://pagos.example.com/webhooks/mercado_pago
   DEFAULT_PAYMENT_PROVIDER=mercado_pago_qr
   ```

---

## 3. Interoperable QR Compatibility

- **Argentina (`es-AR`):** Mercado Pago Dynamic QR codes follow the BCRA **Transferencias 3.0 / QR Interoperable** EMVCo standard, allowing customers to pay using **Mercado Pago, MODO, Ualá, Personal Pay, Brubank, Naranja X**, and participating bank apps.
- **Other LatAm Countries:** Set `MERCADO_PAGO_LOCALE` (`es-UY`, `es-CL`, `es-MX`, `es-CO`, `pt-BR`) to match your Mercado Pago account region.
