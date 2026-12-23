# RFC-006: Own-Cadete Delivery Dispatch vs. Delivery Cooperativas (Rosario Pilot)

- **Status:** Deferred (Post-Product-Market Fit · Updated with MiroFish #2 Findings)
- **Date:** 2026-12-23
- **Related:** [Wardley Strategy Map](../strategy-wardley-map.md), [RFC-002: Post-PMF Tech Stack](./002-post-pmf-tech-stack-and-scaling-upgrades.md), [RFC-005: Hotwire Native](./005-hotwire-native-mobile-apps.md)
- **Decision:** Keep delivery features **hidden from the default `/hola` & `barrio` tiers** until PMF. Split into two strictly separate initiatives:
  1. **This RFC (Own-Cadete Dispatch):** Offered as an **optional monthly add-on** (or included in `comercio`/`cooperativa` with Annual = "2 months free" discount, **never** gated behind mandatory 12-month prepay) for stores using their own or neighborhood *cadetes*.
  2. **Separate Future PRD & RFC (Delivery Cooperativas):** Multi-store rider collectives operating as additional `cooperativa` tenants on Fidecard (starting in Rosario), deferred until Fidecard exceeds **100 paying shops** (or 30+ dense stores in one 2 km² zone).

---

## 1. Why This Separation Protects Fidecard
- **Zero Idle-Rider Risk:** Stores with their own *cadetes* (or ad-hoc neighborhood *cadetes*) manage their own delivery capacity. Fidecard never subsidizes rider wait times or guarantees 2.5–3 trips/hour.
- **Argentine Cashflow Reality (MiroFish Adjustment):** Neighborhood merchants reject 12-month upfront SaaS prepay (`2/10` in simulation). Offering Own-Cadete Dispatch as a **monthly add-on** lets merchants pay out of the 30%+ PedidosYa commissions they save *that same month*, while Annual billing remains an optional discount.
- **Kitchen Speed Requirement:** Busy *rotiserías* need **58mm/80mm thermal *comanda* printing** (via RawBT or `RFC-005` Bluetooth bridge) alongside the dispatch screen so cashiers don't handwrite orders.

---

## 2. Scope of Own-Cadete Dispatch (Hidden / Monthly Add-On)
- **Entitlement Gate (`Billing::Entitlements`):** `own_delivery_dispatch: false` by default on `barrio`, `comercio`, and `cooperativa`; enabled via `plan_overrides` or a monthly add-on.
- **Merchant Flow (`Caja` / `/orders/:id`):** Assign an order to a store *cadete* (or shareable 1-tap dispatch link) with pickup/dropoff address, delivery fee, payment method (`Efectivo` / `Transferencia` / `MP`), and thermal *comanda* print.
- **Cadete View (`/reparto/:token`):** Mobile-friendly PWA screen showing upfront fee, addresses, 1-tap Google Maps/WhatsApp links, and status buttons (*En camino → Entregado*).
- **Shopper Public Receipt (`/pay/:token`):** Transparent 3-line breakdown (`Producto` + `Envío` + `\$0 comisión Fidecard`) + live delivery status, plus neutral bag-flyer copy (*"Pedí directo y sumá puntos en tu Tarjeta Fidecard"*, avoiding explicit anti-PedidosYa wording that risks merchant delisting).

---

## 3. Deferred to a Separate Future PRD & RFC: Delivery Cooperativas Running Through Fidecard Pagos
Building a multi-store **Rider Network** (starting in Rosario, disrupting PedidosYa/Rappi with public fees, zero-penalty declines, and direct payouts) will be scoped in its own **PRD + RFC** only after reaching **>= 100 paying shops** (or >= 30 dense stores in one Rosario zone such as Centro/Pichincha).

**Operating Model — Operated as an Additional `cooperativa` Tenant:**
- **Legal Form (`Cooperativa de Servicios`):** Must be structured as a *Cooperativa de Servicios* (not *Cooperativa de Trabajo*) where Monotributista riders act as independent members under their **own CUIT / Alias / CVU** (`FiscalIssuer`), with **zero algorithmic subordination** from Fidecard (no fixed tariffs, mandatory shifts, acceptance quotas, or fund custody).
- **Native Push Prerequisite (`RFC-005`):** Unlike shoppers and store cadetes (where PWA works well), full-time moto riders in rain/traffic need **Hotwire Native (`APNs` / `FCM`)** so OS battery savers don't kill trip alerts in a pocket.
- **Safety & Growth Mechanics (MiroFish Adjustments):**
  - **Cash-on-Delivery Cap:** Configurable max cash-in-hand limit per rider to reduce robbery exposure during night shifts.
  - **Recurring Rider Onboarding Bounty:** Share a transparent cut (e.g., `\$100 ARS` from Fidecard's `\$200 ARS` flat network fee) on every order from stores a rider personally onboards, turning riders into a zero-CAC street sales force.
- **Unit-Economics Guardrails:**
  - **Rider Density Threshold:** >= 2.5–3 trips/hour (`\$5.000–\$7.500 ARS/hr` @ `\$1.800–\$2.500/trip`), requiring ~120+ daily orders in one 2 km² zone.
  - **Fidecard Revenue:** `cooperativa` SaaS MRR + transparent flat network fee (e.g. `\$200 ARS`/order on the 3-line receipt: *Producto \$10.000 · Repartidor \$2.000 · Red Fidecard \$200*), generating ~`\$2.080.000 ARS/mo` at 100 shops while still saving merchants ~85–90% vs. PedidosYa/Rappi.
