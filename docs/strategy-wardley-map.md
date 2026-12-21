# Fidecard Pagos — Wardley Mapping & Post-Foundation Strategy

> **Core Premise:** Every roadmap decision must first unlock **Product-Market Fit (PMF)** with real merchants in Argentina before scaling infrastructure, expanding internationally, or building Genesis-stage ecosystems on top of empty shelves.

---

## 1. Strategic Landscape: The Wardley Map

- **Y-Axis (Value Chain / Visibility):** What the merchant or shopper directly feels at the top -> invisible platform & infrastructure utilities at the bottom.
- **X-Axis (Evolution):** **I. Genesis** (novel, uncertain) -> **II. Custom-Built** (differentiating moat) -> **III. Product** (market standard) -> **IV. Commodity** (utility, don't over-build).
- **Legend:** `[DONE]` Shipped · `[RFC]` Postponed RFC · `[NEW]` Proposed Strategic Bet · `--->` Direction of evolution / strategic play.

```text
VISIBILITY (Value Chain)
▲
│  ANCHOR: Argentine Merchant / Cooperative  +  Local Shopper (and future AI Agent)
│
│  [HIGH]  ● Agentic Shopping (Shopper AI) [NEW-1]
│          │   (Genesis: MCP/WhatsApp Agent Checkout)
│          │
│          │         ● Multi-Monotributista Coops [NEW-3]
│          │         │  (1 Store, N CUITs, Agreed Split)
│          │         │
│          │         │          ● Dynamic Pricing [NEW-2]
│          │         │          │  (v1 Rules -> v2 Algo)
│          │         │          │
│          │         │          │        ● Loyalty & Digital Card [DONE]
│          │         │          │        ● Mobile Cashier & Catalog [DONE]
│          │         │          │        ● Monotributo Alerts [DONE]
│          │         │          │        │
│  [MID]   │         └────┬─────┘        ├───> ● Live ARCA WSAA/WSFE [RFC-003]
│          │              │              │       (Required for real PMF!)
│          │              ▼              ▼
│          │         ● Multi-Tenant Store & Atomic Stock Ledger [DONE]
│          │         ● Obsidian Design System & PWA [DONE]
│          │                            │
│          │                            ├───> ● Offline Cashier [RFC-002a]
│          │                            │
│  [LOW]   │                            │                   ● Payments (MP QR / Transfer / Cash) [DONE]
│          │                            │                   ● Intl Stripe Wallets [RFC-001]
│          │                            │                   ● Scaling Stack (PG/Solid/Native) [RFC-002b]
│          │                            │                   ● Rails 8 + SQLite + Docker [DONE]
└──────────┴────────────────────────────┴───────────────────┴─────────────────────────────────────────►
           I. GENESIS             II. CUSTOM-BUILT      III. PRODUCT              IV. COMMODITY
                                            EVOLUTION
```

### Value Chain Dependencies (What Unlocks What)

```mermaid
flowchart TD
    PMF["PMF Goal: 10-20 Active Daily Shops in Argentina"]

    ARCA["RFC-003: Live ARCA WSAA/WSFEv1"] --> PMF
    OFFLINE["RFC-002a: Resilient Offline Cashier"] --> PMF
    COOPS["Bet 3: Multi-Monotributista Coops"] --> PMF
    PRICING1["Bet 2a: Practical Pricing Rules (Inflation/FX/Expiry)"] --> PMF

    PMF -->|"Real live stock + real transaction history"| PRICING2["Bet 2b: Algorithmic Dynamic Pricing"]
    PMF -->|"Real live catalogs + live stock"| AGENTIC["Bet 1: Agentic Shopping (Store MCP + Agent Checkout)"]
    PMF -->|"Revenue & scale proof"| SCALE["RFC-002b: Postgres/Litestream + Solid Queue + Hotwire Native"]
    PMF -->|"Regional expansion"| INTL["RFC-001: International Stripe Apple/Google Pay"]
```

---

## 2. Prioritized Execution Sequence (PMF-First)

| Phase | Initiative | Wardley Stage | Why Now? | Success Metric |
| --- | --- | --- | --- | --- |
| **Phase 0** | **Merchant Discovery + Pilot Onboarding** | Discovery | Validate with 10–15 local shops & shared spaces using the live app. | 3–5 pilot shops commit to trying Fidecard once live ARCA billing is active. |
| **Phase 1** | **RFC-003: Live ARCA `WSAA`/`WSFEv1` on `FiscalIssuer`** | Stage III (Table Stakes) | Removes the #1 adoption blocker. Extracting `FiscalIssuer` (`Store has_many :fiscal_issuers`) makes Coops seamless with zero rework. | First 50 real legally valid Facturas C emitted by pilot shops. |
| **Phase 2** | **Bet 3: Multi-Monotributista Coops** | Stage II (Moat) | Shared store & inventory with N individual CUITs, per-member Monotributo caps, and agreed profit-split ledger. | 3+ cooperative / shared shops running daily register & monthly settlement. |
| **Phase 3** | **Bet 2a: Practical Dynamic Pricing v1** + **RFC-002a (Offline Cashier)** | Stage II/III | Bulk inflation/USD repricing + time-window/clearance markdowns; starts collecting elasticity data. | >= 70% weekly retention across 15–20 active shops (PMF achieved). |
| **Phase 4** | **Bet 1: Agentic Shopping v1** & **Bet 2b: Algorithmic Pricing v2** | Stage I (Genesis) | Live store catalogs + stock unlock per-store MCP servers returning `/pay/:token` links; real sales history powers algorithmic pricing. | First agent-assisted orders completed & measurable margin lift. |
| **Phase 5** | **RFC-002b (Postgres/Solid/Hotwire Native)** & **RFC-001 (Intl Stripe)** | Stage IV (Commodity) | Scale proven PMF cleanly without premature complexity. | 100+ active stores & first non-AR market pilot. |
