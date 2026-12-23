# RFC-006: Fidecard "Envío Justo" — Fair Neighborhood Delivery & Rosario Step-1 Pilot

- **Status:** Deferred (Post-Product-Market Fit)
- **Date:** 2026-12-23
- **Related:** [Wardley Strategy Map](../strategy-wardley-map.md), [RFC-002: Post-PMF Tech Stack](./002-post-pmf-tech-stack-and-scaling-upgrades.md), [RFC-005: Hotwire Native](./005-hotwire-native-mobile-apps.md)
- **Decision:** Do **not** build a 3-sided consumer marketplace pre-PMF. Once core POS + Loyalty + ARCA PMF is validated, launch **"Envío Justo"** as a zero-commission, merchant-and-rider-first dispatch module starting with a **Rosario-only beachhead pilot (Step 1)**.

---

## 1. Market Diagnosis: PedidosYa & Rappi Bad Practices → Fidecard Rules

| Incumbent Pain Point (Argentina) | Who Suffers | Fidecard "Envío Justo" Rule |
| :--- | :--- | :--- |
| **Blind trip acceptance** (payout & exact distance hidden) | Riders | **100% Upfront Offer Card:** Exact ARS fee, tip, pickup → dropoff distance, and payment method shown *before* accepting. |
| **Algorithmic rank penalties** for declining bad trips | Riders | **Zero-Penalty Decline:** Rejecting an offer never lowers rank, visibility, or future dispatches. |
| **Delayed weekly payouts & platform float** | Riders & Stores | **Instant Direct Settlement:** Cash or direct Transferencia (Alias/CVU) / Mercado Pago to the rider and store. |
| **Black-box automated account bans** | Riders & Stores | **No Algorithmic Bans:** Transparent dispute log reviewed locally; no unilateral automated deactivation. |
| **25–35% commission + 21% IVA (~30–42% real cost)** | Merchants | **0% Per-Order Commission:** Included in flat ARS SaaS (`comercio` \$14.900 / `cooperativa` \$29.900). |
| **Hidden service fees & +30% menu markups** | Shoppers | **Public 3-Line Fee Receipt:** Shopper, merchant, and rider all see: `Producto` + `100% Envío Repartidor` + `\$0 Fidecard`. |

---

## 2. Commercial Upside & Strategic Moats (Beyond Fair Trade)
1. **Zero-CAC Street Sales Force:** Riders deliver to 10–20 neighborhood stores daily; keeping 100% of their fee gives them a direct incentive to recruit non-Fidecard stores. Meanwhile, merchants slipping *"Pedí directo sin +30% de recargo"* flyers into PedidosYa/Rappi bags convert incumbent ad spend into Fidecard loyalty users.
2. **Higher ARPU & Lower Churn:** Combining **Caja + Fidelidad + ARCA + Despacho** embeds Fidecard into daily fulfillment and drives upgrades from `barrio` (\$0) to `comercio` (\$14.900) and `cooperativa` (\$29.900).
3. **Higher Ticket Size & Off-Peak Volume:** Delivery increases average ticket size and sustains sales during rain/weekends, routing every order through `/pay/:token` and `/fidelidad/:code`.
4. **Data Layer for Post-PMF Bets:** Unlocks multi-store neighborhood bundles (*carnicería + verdulería + panadería* in 1 trip) and feeds the local inventory/demand graph needed for **Agentic Shopping** and **Dynamic Pricing**.
5. **Rider Monotributo & Cooperativa Monetization:** Reuses `Fiscal::MonotributoMonitor` and `Invoice` flows to offer riders an opt-in Monotributo/invoicing/group-insurance companion without taking a % cut of deliveries.

---

## 3. High-Level RFC: Rosario-Only Rider App & Dispatch Pilot (Step 1)

### Why Rosario First
- **Dense, flat, bike/moto-friendly neighborhoods:** Concentrating initial liquidity in 3–4 adjacent Rosario *barrios* (e.g., **Centro, Pichincha, Pellegrini/Abasto, Echesortu**) avoids city-wide deadhead mileage.
- **High independent merchant density & cooperative culture:** Strong base of *almacenes, rotiserías, dietéticas,* and *cooperativas* paying 30%+ to incumbents, plus organized local riders looking for transparent alternatives.

### High-Level Architecture (Built on Existing Rails 8.1 + Hotwire + PWA)
1. **Zero New Stack Required for Step 1:**
   - Reuse the existing **Rails 8.1 + Hotwire + Tailwind CSS v4 + Solid Queue** monolith and **PWA install infrastructure** (`pwa_install_controller.js` + dynamic manifest so riders install `/reparto` on Android/iOS in 10 seconds with zero App Store delay).
2. **Core Domain Objects (CQRS):**
   - `RiderProfile` (scoped to Rosario pilot): `name`, `phone`, `vehicle_type` (`bicicleta` / `moto`), `alias_or_cvu` (for instant direct transfers), `cuit` (optional, for Monotributo tracking), `active_zone` (e.g., `rosario_centro`, `rosario_pichincha`, `rosario_echesortu`), `verified`.
   - `DeliveryDispatch`: `store_id`, `order_id`, `rider_id` (nullable until claimed), `pickup_address`, `dropoff_address`, `distance_km`, `delivery_fee_ars`, `tip_ars`, `payment_method`, `status` (`open`, `accepted`, `picked_up`, `delivered`, `cancelled`), `public_token`.
   - Commands (`app/commands/deliveries/`): `CreateDispatch`, `AcceptDispatch` (with `with_lock` race-condition guard), `DeclineDispatch` (logged only for routing, **never** penalizes rider), `AdvanceStatus`.
3. **3 Surfaces in Step 1:**
   - **Merchant (`Caja` / `OrdersController#show`):** Toggle *"Con envío (Rosario)"*, set transparent `delivery_fee_ars` + dropoff address, and either assign a store's own *cadete* or publish to the Rosario neighborhood dispatch board.
   - **Rider PWA (`/reparto` & `/reparto/:token`):** Live list of open Rosario dispatches showing **exact `delivery_fee_ars` + `tip_ars` + distance + addresses upfront**, 1-tap **Aceptar** / **Pasar (sin penalización)**, and 1-tap WhatsApp / Google Maps deep-link to pickup & dropoff.
   - **Shopper Public View (`/pay/:token` & `/envio/:token`):** Displays the **Public 3-Line Fee Breakdown** (`Producto` + `100% Envío Repartidor` + `\$0 Fidecard`) and live delivery status.

### Step 1 Pilot Guardrails & Entry Gate
- **Phase 0 Gate (Before Writing Code):** Validate with **10 Rosario merchants** and **10 Rosario riders** in a 2-week WhatsApp concierge test (confirming >= 30 weekly deliveries/zone and direct Alias/Cash settlement reliability).
- **Legal Framing:** Fidecard operates strictly as **dispatch & POS SaaS**; merchants and independent/coop riders agree on fees directly, with zero exclusivity, zero mandatory shifts, and zero algorithmic penalties.
- **Step 1 Success Metric:** >= 500 completed transparent deliveries in Rosario within 60 days, >= 80% rider retention, and measurable merchant upgrades from `barrio` to `comercio`/`cooperativa`.
