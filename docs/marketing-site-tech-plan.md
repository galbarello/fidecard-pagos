# Technical Execution Plan: Marketing Site Video Showcase & Conversion Polish

- **Date:** 2026-12-26
- **Target:** `/hola` (`LandingController#show`, `app/views/landing/show.html.erb`)
- **Constraints:** Zero external video hosting/trackers (no YouTube/Vimeo/Loom), Rails 8.1 + Hotwire (Stimulus) + Tailwind CSS v4, zero horizontal overflow across iPhone/Android/Desktop.

---

## PR 1 — Automated Product Videos & Interactive iPhone Showcase

### 1. Reproducible Playwright Recorder (`e2e/scripts/record-marketing-videos.js`)
- Connects to the running app (`BASE_URL`, default `http://localhost:3000`).
- Uses Playwright `browser.newContext({ viewport: { width: 390, height: 844 }, recordVideo: { dir: ..., size: { width: 390, height: 844 } } })` to record 3 deterministic walkthroughs from `/demo`:
  1. **`caja-qr.webm` (+ `.png` poster):** Starts demo → opens `/cashier` → adds product to cart → charges via Cash / QR → shows receipt.
  2. **`fidelidad-tarjeta.webm` (+ `.png` poster):** Opens `/customers` → opens customer loyalty card `/fidelidad/:code` → shows QR, points, and accelerators.
  3. **`factura-monotributo.webm` (+ `.png` poster):** Opens `/sales` → opens `/fiscal` Monotributo 12m gauge → opens an authorized Factura C with CAE & ARCA QR.
- Saves assets to `public/videos/` (converted to H.264 `.mp4` via `ffmpeg` if available for universal iOS Safari playback, with `.webm` fallback).

### 2. Stimulus Showcase Controller (`app/javascript/controllers/video_showcase_controller.js`)
- Manages 3 touch-friendly tabs (`caja`, `fidelidad`, `fiscal`), swaps `<video>` `poster` + `<source>` (or toggles pre-rendered `<video>` panels so tab switching is instant with zero flicker), updates caption & deep-link CTA, and pauses inactive clips.

### 3. UI Integration (`app/views/landing/show.html.erb`)
- Adds `#ver-en-accion` section right below the Hero with a Tailwind CSS **iPhone frame mockup** (`max-w-[300px]` centered), 3 accessible `role="tab"` buttons (`min-h-[44px]`), and `<video autoplay muted loop playsinline preload="metadata">`.

### 4. Verification
- `e2e/tests/landing.spec.js`: verifies all 3 tabs switch active video panels cleanly and zero console/page errors or horizontal overflow across iPhone, Android, and Desktop.
- Full `docker compose up -d --build && bin/ci` (`ci/local-bin-ci`).

---

## PR 2 — Conversion Polish
- **"Cómo empezás en 3 pasos"** visual strip.
- **Scannable Objection-Buster Pills** (`Sin entrar a ARCA`, `Sin lectoras ni PC`, `0% comisión Efectivo/Transferencia`).
- **Sticky Mobile Bottom CTA (`sm:hidden`)** + prominent cross-links to `/calculadora-monotributo`, `/facturitas-alternativa`, and `/instalar`.
