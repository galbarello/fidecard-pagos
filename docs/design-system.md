# Fidecard Pagos — Design System & Brand Guidelines

Fidecard Pagos uses a mobile-first, offline-capable fintech design system built natively on **Tailwind CSS v4 (`@theme`)** and **Propshaft** (`app/assets/tailwind/application.css`).

---

## 1. Brand Identity & Logo Assets

- **Concept:** Geometric **"F" ribbon monogram** paired with an **emerald-mint settlement & loyalty spark** inside a dark Obsidian-to-Cobalt squircle (`rx="116"`).
- **Files:**
  - `public/icon.svg` — Master scalable vector app icon.
  - `public/icon.png` — Rasterized `512×512` PNG for PWA / iOS `apple-touch-icon` / Android maskable icon.
  - `public/favicon.ico` — `32×32` browser favicon.
  - `app/views/shared/_brand_logo.html.erb` — Reusable lockup partial supporting `variant: :mark | :full`, `theme: :dark | :light`, and `size: :sm | :md | :lg`.
  - `app/views/pwa/manifest.json.erb` — Configured with `theme_color: "#090E1A"` and `background_color: "#F4F6FA"`.

---

## 2. Color Palette ("Obsidian Fintech & Mint Trust")

All palette tokens are declared in `app/assets/tailwind/application.css` under `@theme`:

| Token | Hex | Tailwind Utility | Usage |
| --- | --- | --- | --- |
| `--color-ink-950` | `#090E1A` | `bg-ink-950`, `text-ink-950` | Sticky header, PWA chrome, dark accents, primary headings |
| `--color-ink-900` | `#0F172A` | `text-ink-900` | Primary body copy |
| `--color-ink-600` | `#475569` | `text-ink-600` | Secondary labels and metadata |
| `--color-canvas` | `#F4F6FA` | `bg-canvas` | Page background |
| `--color-surface` | `#FFFFFF` | `bg-surface` | Elevated cards and focused inputs |
| `--color-surface-muted` | `#EEF2F7` | `bg-surface-muted` | Resting inputs, subtle pills, segmented tab tracks |
| `--color-border` | `#DDE3EE` | `border-border` | Hairline card and section dividers |
| `--color-brand-600` | `#1E5EFF` | `bg-brand-600`, `text-brand-600` | Primary CTAs, active mobile tab indicator |
| `--color-brand-700` | `#1547CC` | `bg-brand-700`, `text-brand-700` | Primary CTA hover, highlighted prices |
| `--color-trust-600` | `#059669` | `bg-trust-600`, `text-trust-600` | Approved states, revenue KPIs, WhatsApp actions |
| `--color-loyalty-600` | `#D97706` | `bg-loyalty-600`, `text-loyalty-600` | Loyalty points, accelerators, preventive warnings |
| `--color-fiscal-600` | `#4F46E5` | `bg-fiscal-600`, `text-fiscal-600` | ARCA Factura Digital badges and fiscal controls |
| `--color-danger-600` | `#E11D48` | `bg-danger-600`, `text-danger-600` | Exclusion-risk alerts, Nota de Crédito C, destructive actions |

---

## 3. Offline Self-Hosted Typography

All fonts live locally in `app/assets/fonts/` as variable `.woff2` files (Latin + Latin-Ext for Spanish diacritics), requiring **zero external CDN calls** and working reliably in air-gapped Docker environments:

| Role | Font Family | CSS Variable | Usage |
| --- | --- | --- | --- |
| **Display / Headings** | `Plus Jakarta Sans` | `--font-display` | `h1`, `h2`, `h3`, brand wordmark (`letter-spacing: -0.02em`) |
| **UI Body** | `Inter` | `--font-sans` | Forms, navigation, lists, buttons, badges |
| **Financial & Codes** | `JetBrains Mono` | `--font-mono` | Currency figures (`.fc-money` with `tabular-nums`), CAE, CUIT, EAN, `FID-` codes |
| **POS Receipt Heritage** | `LCDDotRegular` / `Digital7` | `.lcddisplay` | Preserved exclusively for the signature retro-green approved POS slip |

---

## 4. Semantic Component Primitives (`@layer components`)

- `.fc-card` / `.fc-card-muted` — Standard elevated white surface (`rounded-2xl`, hairline `--color-border`, soft `--shadow-card`).
- `.fc-input` / `.fc-label` — Accessible `min-h-[48px]`, `16px` (`text-base`) inputs preventing iOS Safari auto-zoom, with Cobalt focus ring.
- `.fc-btn` + `.fc-btn-primary` / `.fc-btn-secondary` / `.fc-btn-trust` / `.fc-btn-danger` — Guaranteed `>= 48px` touch targets with tactile `active:scale-[0.985]` feedback.
- `.fc-money` — `JetBrains Mono` with `font-variant-numeric: tabular-nums` so amounts, KPIs, and totals align vertically without layout jitter.

---

## 5. Mobile & Print Ergonomics

- **Touch targets:** Minimum `44px × 44px` (`48px`–`54px` for primary checkout CTAs).
- **Safe areas:** `.safe-top` and `.safe-bottom` honor `env(safe-area-inset-*)` on iPhone notches and home indicators.
- **Print styles (`@media print`):** Navigation headers, footers, and shadows hide automatically via `print:hidden`, producing clean printable `/factura/:token` PDFs.
