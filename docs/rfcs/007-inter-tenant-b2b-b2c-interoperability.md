# RFC-007: Inter-Tenant Interoperability (B2B, B2B→B2C & Coalition B2C)

- **Status:** Deferred (Post-Product-Market Fit)
- **Date:** 2026-12-23
- **Related:** [Wardley Strategy Map](../strategy-wardley-map.md), [RFC-004: CQRS Architecture](./004-domain-objects-cqrs-lite-scaling-plan.md), [RFC-006: Fair Neighborhood Delivery](./006-fair-neighborhood-delivery.md)
- **Decision:** Preserve strict single-tenant `store_id` isolation (`current_store`) across all controllers during pre-PMF. Post-PMF, enable explicit opt-in interoperability between two or more Fidecard `Store` tenants (e.g., *Panadería ↔ Bar*, *Comercio ↔ Cooperativa de Reparto*, *Distribuidora ↔ Almacén*) via a bilateral **`StorePartnership`** layer and atomic CQRS Commands.

---

## 1. Core Architectural Rule: Bridge Explicitly, Never Weaken Isolation
- All existing POS, Inventory, Loyalty, and Fiscal controllers remain strictly scoped to `current_store`.
- Cross-tenant interactions are unlocked only when two stores establish an active **`StorePartnership`** (`requester_store_id`, `partner_store_id`, `partnership_type`: `b2b_supply` | `b2b2c_consignment` | `b2b2c_delivery` | `b2c_coalition`, `terms_json`, `status`).
- Cross-tenant state mutations execute exclusively through **explicit CQRS Commands** (`ActiveRecord::Base.transaction` + `with_lock` on both stores' records).

---

## 2. The 3 Interoperability Patterns

### Pattern 1 — Pure B2B Supply (*Panadería → Bar / Café*, *Distribuidora → Almacén*)
- **Use Case:** A neighborhood bakery supplies *medialunas* and bread every morning to a café across the street.
- **Flow (`Partnerships::CreateB2bOrder`):**
  1. Supplier store (`Panadería`) exposes selected `Product` records with `b2b_available: true` and partner pricing.
  2. Buyer store (`Bar`) submits a restock order from its Fidecard admin.
  3. One atomic Command:
     - Creates a Sale `Order` in `Panadería` (`buyer_store_id = Bar.id`) and deducts `Panadería` stock.
     - Emits the ARCA `Invoice` from `Panadería`'s `FiscalIssuer` to `Bar`'s CUIT.
     - Logs an incoming `StockMovement` (+qty) in `Bar`'s inventory upon delivery confirmation.
- **Strategic Upside:** Zero double data entry and **viral B2B acquisition** (suppliers pull neighboring bars/kioscos onto Fidecard).

### Pattern 2 — B2B → B2C (*Consignment Cross-Selling* & *Delivery Cooperativas*)
- **Variation A — Consignment (*Panadería* + *Bar*):**
  - The Bar sells the Panadería's *tortas/alfajores* directly to walk-in consumers (**B2C**) via `Caja`.
  - Consignment items carry `origin_store_id = Panaderia.id` and an agreed split in `StorePartnership#terms_json` (e.g., 70/30).
  - `Orders::ApplyPaymentResult` records the consumer B2C sale on the Bar and creates a `PartnershipSettlement` payable entry for the Panadería.
- **Variation B — Store + Delivery Cooperativa (`RFC-006`):**
  - Store A owns the **B2C product sale** (`Order` + `Invoice`).
  - Store B (a **Delivery Cooperativa** `cooperativa` tenant) claims the **B2B dispatch leg** (`DeliveryDispatch`) and settles directly with its Monotributista rider (`FiscalIssuer`).

### Pattern 3 — Multi-Store B2C (*Neighborhood Coalition Loyalty & Shared Cart*)
- **Use Case:** *Panadería + Carnicería + Bar* on the same block share coalition points (*"Sumá en la cuadra, canjeá en el Bar"*).
- **Architecture:**
  - `Customer` (`loyalty_code`) stays isolated per `store_id` to protect private merchant lists.
  - Opt-in **`CoalitionPass`** (keyed by normalized phone/hash) links participating `Customer` records under an active `b2c_coalition` `StorePartnership`.
  - **`CoalitionLedger`** tracks points issued vs. redeemed per store so monthly B2B clearing prevents one merchant from subsidizing another's discounts.

---

## 3. Recommended Post-PMF Rollout Sequence
1. **Step 1 — B2B Supply (*Panadería → Bar*):** Cleanest accounting/legal model, zero consumer CAC, strong B2B viral loop.
2. **Step 2 — B2B → B2C (`Cooperativa` Delivery & Consignment):** Activated once neighborhood clusters reach 30+ active stores.
3. **Step 3 — Multi-Store B2C Coalition & Shared Cart:** Foundation for neighborhood-level **Agentic Shopping** baskets ([Wardley Strategy Map](../strategy-wardley-map.md)).
