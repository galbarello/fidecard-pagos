# RFC-003: Live ARCA (ex-AFIP) `WSAA` + `WSFEv1` Electronic Invoicing

- **Status:** Implemented (PRs #45 & #46 — `FiscalIssuer`, encrypted X.509 credentials, zero-CLI CSR generator, `WsaaClient`, `WsfeClient`, `ArcaLiveGateway`, `GatewayFactory`)
- **Date:** 2026-12-20
- **Depends On:** Factura Digital Phase 1 (PRs #39, #40, #41)

---

## 1. Context & Current State

Phase 1 of **Factura Digital & Monotributo Alerts** is live in Fidecard Pagos with zero external runtime dependencies:

- **Store Fiscal Profile & CUIT Modulo-11 Validation (`/fiscal`):** Stores configure their CUIT, `tax_condition` (`monotributo`, `responsable_inscripto`, `exento`), `monotributo_category` (`A`–`K`), `fiscal_activity_type` (`goods` / `services`), `punto_de_venta`, `prior_12m_external_revenue`, and custom alert thresholds (`monotributo_warn_pct`, `monotributo_critical_pct`).
- **Rolling 12-Month Monotributo Monitor (`Fiscal::MonotributoMonitor`):** Evaluates authorized `Factura C` minus authorized `Nota de Crédito C` over the last 365 days plus external prior revenue against `config/monotributo_scales.yml`. Surfaces sensible, non-nagging warnings at configurable category thresholds, exclusion-risk confirmation guards (`>= 90%` of Category K or unit price above the goods cap), and January/July recategorization window reminders.
- **Offline ARCA Mock Gateway (`Fiscal::ArcaMockGateway`):** Allocates atomic sequential `cbte_nro` per `(store_id, punto_de_venta, cbte_tipo)`, generates a realistic 14-digit mock `CAE` and 10-day `cae_due_date`, and renders the official ARCA RG 4892/2020 Base64 JSON QR code on `/invoices/:id` and `/factura/:token`.
- **One-Tap Factura C & Nota de Crédito C:** Merchants emit Factura C directly from `/orders/:id` and annul with Nota de Crédito C from `/invoices/:id`, with WhatsApp sharing and `/sales` invoice badges.

Because live ARCA production emission requires per-merchant **Clave Fiscal Nivel 3**, X.509 certificate provisioning in ARCA's *Administrador de Relaciones*, and a dedicated *Punto de Venta Web Service*, live SOAP integration is intentionally deferred until merchant onboarding.

---

## 2. Proposed Live Architecture (`WSAA` + `WSFEv1`)

### 2.1 Gateway Interface Compatibility
`Fiscal::ArcaLiveGateway` will implement the exact same `authorize!` signature as `Fiscal::ArcaMockGateway`, selected per store via `store.arca_environment`:

- `mock` (default) -> `Fiscal::ArcaMockGateway`
- `homologacion` -> `Fiscal::ArcaLiveGateway` targeting ARCA testing endpoints:
  - WSAA: `https://wsaahomo.afip.gov.ar/ws/services/LoginCms`
  - WSFEv1: `https://wswhomo.afip.gov.ar/wsfev1/service.asmx`
- `produccion` -> `Fiscal::ArcaLiveGateway` targeting ARCA production endpoints:
  - WSAA: `https://wsaa.afip.gov.ar/ws/services/LoginCms`
  - WSFEv1: `https://servicios1.afip.gov.ar/wsfev1/service.asmx`

### 2.2 Per-Store Credential Storage
Add encrypted columns to `stores` using Rails 8 **Active Record Encryption** (`encrypts`):

- `arca_cert_pem` (`text`) — X.509 certificate issued by ARCA
- `arca_private_key_pem` (`text`) — RSA 2048 private key (generated in-app via CSR wizard so merchants never handle OpenSSL commands)
- `arca_ta_token` (`text`), `arca_ta_sign` (`text`), `arca_ta_expires_at` (`datetime`) — cached WSAA Ticket de Acceso (valid ~12 hours; refreshed automatically when `< 15 minutes` remain)

### 2.3 `WSAA` Authentication Flow (`Fiscal::WsaaClient`)
1. Build XML `LoginTicketRequest` (TRA) for service `wsfe` with `generationTime` (`now - 10m`) and `expirationTime` (`now + 10m`).
2. Sign TRA using `OpenSSL::PKCS7.sign(cert, key, tra_xml, [], OpenSSL::PKCS7::BINARY)` and Base64-encode DER output.
3. POST SOAP `loginCms` to WSAA endpoint.
4. Parse `token`, `sign`, and `expirationTime` from `loginCmsReturn` and cache on the `Store` record under `store.with_lock`.

### 2.4 `WSFEv1` Emission Flow (`Fiscal::WsfeClient`)
1. Acquire `store.with_lock` to serialize voucher numbering per `(store_id, punto_de_venta, cbte_tipo)`.
2. Call `FECompUltimoAutorizado(PtoVta, CbteTipo)` to fetch ARCA's authoritative last voucher number (`next_nro = last_nro + 1`).
3. Build `FECAESolicitar` payload:
   - `Concepto`: `1` (Productos), `2` (Servicios), or `3` (Productos y Servicios) derived from `store.fiscal_activity_type`.
   - `DocTipo` (`99` Consumidor Final, `96` DNI, `80` CUIT) & `DocNro`.
   - `ImpTotal`, `ImpNeto` (for Factura C / NC C, `ImpIVA = 0`, `ImpTotConc = 0`, `ImpOpEx = 0`).
   - For `Nota de Crédito C` (`CbteTipo = 13`): include `<CbtesAsoc>` referencing `associated_invoice` (`Tipo`, `PtoVta`, `Nro`, `Cuit`, `CbteFch`).
4. Persist `cae`, `cae_due_date`, `status` (`authorized` / `rejected`), and full sanitized `raw_response` (including ARCA `Observaciones` / `Errors`).
5. Handle network timeouts idempotently via `FECompConsultar` before retrying so a voucher is never double-emitted.

---

## 3. Merchant Onboarding UX (Zero-CLI CSR Flow)

1. Merchant clicks **"Generar solicitud de certificado (CSR)"** in `/fiscal`.
2. App generates an RSA-2048 private key (encrypted at rest) and lets the merchant download `fidecard-<cuit>.csr`.
3. Guided checklist shows the merchant how to upload the CSR in ARCA (*WSASS* for Homologación or *Administración de Certificados Digitales* for Producción), associate the `wsfe` web service, and create a *Punto de Venta: Factura Electrónica - Monotributo - Web Services*.
4. Merchant uploads the returned `.crt` file on `/fiscal`, clicks **"Probar conexión ARCA"** (`FEDummy` + `FECompUltimoAutorizado`), and switches `arca_environment` to `produccion`.

---

## 4. Future Extensions (Factura A / B for Responsable Inscripto)

The `invoices` table already includes `cbte_tipo` (`1` = Factura A, `6` = Factura B, `11` = Factura C, `13` = Nota de Crédito C). When supporting *Responsable Inscripto* merchants:
- Add `iva_rate` (`21.0`, `10.5`, `0.0`) on `products` / `order_items`.
- Populate `<Iva><AlicIva>` breakdown in `FECAESolicitar` (`ImpNeto` + `ImpIVA = ImpTotal`).
- Enforce buyer CUIT (`DocTipo = 80`) and *Condición IVA Receptor* (RG 5616) for Factura A.

---

## 5. Activation Criteria

Implement this RFC when:
1. At least one active pilot merchant with Clave Fiscal Nivel 3 requests live legally binding ARCA emission from Fidecard Pagos.
2. Production encryption keys (`ACTIVE_RECORD_ENCRYPTION_*`) are provisioned in the deployment environment.
