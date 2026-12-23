# RFC-007: Inter-Tenant Interoperability (B2B, B2B→B2C & Coalition B2C)

- **Status:** Deferred (Post-Product-Market Fit · Updated with MiroFish #2 Findings)
- **Date:** 2026-12-23
- **Related:** [Wardley Strategy Map](../strategy-wardley-map.md), [RFC-004: CQRS Architecture](./004-domain-objects-cqrs-lite-scaling-plan.md), [RFC-006: Fair Neighborhood Delivery](./006-fair-neighborhood-delivery.md)
- **Decision:** Preserve strict single-tenant `store_id` isolation (`current_store`) across all controllers during pre-PMF. Post-PMF, enable explicit opt-in interoperability between two or more Fidecard `Store` tenants (e.g., *Panadería ↔ Bar*, *Comercio ↔ Cooperativa de Reparto*, *Distribuidora ↔ Almacén*) via a bilateral **`StorePartnership`** layer and atomic CQRS Commands — subject to strict **ARCA/IIBB tax-regime guardrails**.

---

## 1. Core Architectural & Tax Guardrails
- All existing POS, Inventory, Loyalty, and Fiscal controllers remain strictly scoped to `current_store`.
- Cross-tenant interactions are unlocked only when two stores establish an active **`StorePartnership`** (`requester_store_id`, `partner_store_id`, `partnership_type`: `b2b_supply` | `b2b2c_consignment` | `b2b2c_delivery` | `b2c_coalition`, `terms_json`, `status`).
- Cross-tenant state mutations execute exclusively through **explicit CQRS Commands** (`ActiveRecord::Base.transaction` + `with_lock` on both stores' records).
- **Tax-Regime Compatibility Gate (MiroFish Adjustment):**
  - Never allow `b2b2c_consignment` when `origin_store` is `monotributo` and `seller_store` is `responsable_inscripto`: selling a Monotributista's goods on an RI POS exposes the RI to **21% IVA + provincial Ingresos Brutos on 100% of the sale** with **zero IVA fiscal credit** from Factura C, wiping out the seller's margin. Default such pairs to `b2b_supply` only.

---

## 2. The 3 Interoperability Patterns

### Pattern 1 — Pure B2B Supply via Digital *Remito* & *Cuenta Corriente* (*Panadería → Bar / Café*)
- **Use Case:** A neighborhood bakery supplies *medialunas* and bread at 6:30 AM to a café across the street, settling *cuenta corriente* every 15–30 days.
- **MiroFish Adjustment (Day-1 Reality):** Do **not** auto-emit an ARCA `Invoice` on every morning bread drop (pushes Monotributistas toward annual/unit caps and creates friction over informal WhatsApp orders).
- **Flow (`Partnerships::RecordB2bRemito`):**
  1. Supplier store (`Panadería`) exposes selected `Product` records with `b2b_available: true` and partner pricing.
  2. Buyer store (`Bar`) confirms the daily drop in 1 tap (or via WhatsApp link) → logs a **Digital *Remito* / *Cuenta Corriente* entry** on both stores and increments `Bar`'s `StockMovement` (+qty).
  3. At the end of the 15- or 30-day cycle, the stores settle the *cuenta corriente* balance and **optionally emit a single consolidated ARCA `Invoice`**.
- **Strategic Upside:** Zero lost paper slips, automatic stock sync, and **viral B2B acquisition**.

### Pattern 2 — B2B → B2C (*Consignment Cross-Selling* & *Delivery Cooperativas*)
- **Variation A — Tax-Compatible Consignment (*Same-Regime Stores*):**
  - Allowed only when both stores pass the **Tax-Regime Compatibility Gate** (e.g., both `monotributo` or both `responsable_inscripto`).
  - `Orders::ApplyPaymentResult` records the consumer B2C sale on the seller store and logs a `PartnershipSettlement` entry for the origin store.
- **Variation B — Store + Delivery Cooperativa (`RFC-006`):**
  - Store A owns the **B2C product sale** (`Order` + `Invoice`).
  - Store B (a **Delivery Cooperativa de Servicios** `cooperativa` tenant) claims the **B2B dispatch leg** (`DeliveryDispatch`) and settles directly with its Monotributista rider (`FiscalIssuer`).

### Pattern 3 — Multi-Store B2C (*Neighborhood Coalition Loyalty & Shared Cart*)
- **Use Case:** *Panadería + Carnicería + Bar* on the same block share coalition points (*"Sumá en la cuadra, canjeá en el Bar"*).
- **Architecture:**
  - `Customer` (`loyalty_code`) stays isolated per `store_id` to protect private merchant lists.
  - Opt-in **`CoalitionPass`** (keyed by normalized phone/hash) links participating `Customer` records under an active `b2c_coalition` `StorePartnership`.
  - **`CoalitionLedger` + Formal Clearing Guardrail:** Tracks points issued vs. redeemed per store and requires formal promotional *reintegro* / discount-settlement documents during monthly clearing so ARCA/API (Santa Fe IIBB) do not reclassify cross-store transfers as taxable commissions.

---

## 3. Recommended Post-PMF Rollout Sequence
1. **Step 1 — B2B Digital *Remito* & *Cuenta Corriente* (*Panadería → Bar*):** Solves a real Day-1 paper-slip pain without forcing per-drop ARCA invoices; drives B2B viral adoption.
2. **Step 2 — B2B → B2C (`Cooperativa` Delivery & Tax-Compatible Consignment):** Activated once neighborhood clusters reach 30+ active stores.
3. **Step 3 — Multi-Store B2C Coalition & Shared Cart:** Foundation for neighborhood-level **Agentic Shopping** baskets ([Wardley Strategy Map](../strategy-wardley-map.md)).
