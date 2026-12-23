# RFC-006: Own-Cadete Delivery Dispatch (Annual Plans) vs. Shared Rider Network

- **Status:** Deferred (Post-Product-Market Fit)
- **Date:** 2026-12-23
- **Related:** [Wardley Strategy Map](../strategy-wardley-map.md), [RFC-002: Post-PMF Tech Stack](./002-post-pmf-tech-stack-and-scaling-upgrades.md), [RFC-005: Hotwire Native](./005-hotwire-native-mobile-apps.md)
- **Decision:** Keep delivery features **hidden by default** (not part of the public `/hola` pitch or `barrio`/`comercio` monthly tiers). Split into two strictly separate initiatives:
  1. **This RFC (Own-Cadete Dispatch):** Offered quietly/exclusively to merchants on **Annual Plans** who **already have their own delivery drivers (*cadetes*)**.
  2. **Separate Future PRD & RFC (Fidecard Rider Network):** Building a shared multi-store rider marketplace (starting in Rosario) is its **own standalone PRD/RFC**, deferred until Fidecard exceeds **100 paying shops** (or 30+ dense stores in one 2 km² zone).

---

## 1. Why This Separation Protects Fidecard
- **Zero Idle-Rider Risk:** Stores with their own *cadetes* already pay/manage their own delivery capacity. Fidecard never has to subsidize rider wait times or guarantee 2.5–3 trips/hour.
- **High-Commitment Annual Cashflow:** Gating own-cadete dispatch behind **Annual Plans** (via `plan_overrides` / `own_delivery_dispatch` entitlement) rewards annual upfront cashflow instead of giving away ops-heavy tooling on \$0 or monthly plans.
- **Clean Architecture:** Building a lightweight `DeliveryDispatch` for a store's own *cadete* requires zero marketplace matching, zero rider onboarding/KYC, and zero payout splitting.

---

## 2. Scope of Own-Cadete Dispatch (Hidden / Annual-Plan Only)
- **Entitlement Gate (`Billing::Entitlements`):** `own_delivery_dispatch: false` by default on `barrio`, `comercio`, and `cooperativa`; enabled via `plan_overrides` (or dedicated annual plan flag) only for qualified annual merchants. Hidden from `/hola` and `/billing` public checklists.
- **Merchant Flow (`Caja` / `/orders/:id`):** Assign an order to one of the store's own *cadetes* with pickup/dropoff address, delivery fee, and payment method (`Efectivo` / `Transferencia` / `MP`).
- **Cadete View (`/reparto/:token`):** Mobile-friendly PWA screen showing upfront fee, addresses, 1-tap Google Maps/WhatsApp links, and status buttons (*En camino → Entregado*).
- **Shopper Public Receipt (`/pay/:token`):** Transparent 3-line breakdown (`Producto` + `Envío` + `\$0 comisión Fidecard`) + live delivery status.

---

## 3. Deferred to a Separate Future PRD & RFC: Delivery Cooperativas Running Through Fidecard Pagos
Building a multi-store **Rider Network** (starting in Rosario, disrupting PedidosYa/Rappi with public fees, zero-penalty declines, and direct payouts) will be scoped in its own **PRD + RFC** only after reaching **>= 100 paying shops** (or >= 30 dense stores in one Rosario zone such as Centro/Pichincha).

**Operating Model — Operated as an Additional `cooperativa` Tenant:**
- Instead of Fidecard employing or directly managing riders, **local rider collectives operate as an additional `cooperativa` store/tenant running through Fidecard Pagos**, reusing Fidecard's `multi_cuit_coop` & `FiscalIssuer` architecture.
- Each rider (Monotributista) participates under their **own CUIT / Alias / CVU** inside the Delivery Cooperativa, keeping full ownership of their earnings, invoices, and Monotributo tracking (`Fiscal::MonotributoMonitor`).
- The Delivery Cooperativa connects to nearby Fidecard merchant stores (`barrio`/`comercio`/`cooperativa`) in its zone, governs its own anti-ban & dispatch rules, and pays Fidecard as a `cooperativa` SaaS tenant (plus optional transparent flat dispatch fee).

Key unit-economics constraints that future PRD must satisfy:
- **Rider Density Threshold:** >= 2.5–3 trips/hour (`\$5.000–\$7.500 ARS/hr` @ `\$1.800–\$2.500/trip`), requiring ~120+ daily orders in one 2 km² zone so riders never sit idle.
- **Fidecard Unit Economics:** Cannot run at `\$0` per delivery below scale; that future PRD should evaluate a transparent flat network fee (e.g. `\$200 ARS`/order on the 3-line receipt: *Producto \$10.000 · Repartidor \$2.000 · Red Fidecard \$200*), generating ~`\$2.080.000 ARS/mo` in dispatch upside at 100 shops alongside `cooperativa` SaaS MRR while still saving merchants ~85–90% vs. PedidosYa/Rappi.
- **Separate Legal, KYC & Ops Scope:** Delivery Cooperativa onboarding, Rosario zone rules, anti-ban governance, and direct Alias/Cash settlement workflows.
