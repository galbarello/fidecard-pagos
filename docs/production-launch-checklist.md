# Production Launch Checklist — Fidecard Pagos

This checklist covers the operational, security, and Argentine compliance verifications required before onboarding live paying merchants.

---

## 1. Domain, TLS & PWA / Camera Readiness
- [ ] Point production DNS (`pagos.<dominio>.com.ar`) to the server IP and enable SSL/TLS (Let's Encrypt via Kamal proxy or Caddy/Nginx).
- [ ] Set `FORCE_SSL=true` in production (enables `assume_ssl`, `force_ssl`, and excludes `/up` healthchecks).
- [ ] Verify HTTPS on iPhone Safari and Android Chrome:
  - [ ] PWA installation banner and `/instalar` QR code open over `https://`.
  - [ ] Barcode / EAN camera scanner modal (`getUserMedia`) prompts and scans without insecure-origin errors.

## 2. Runtime & Secrets Verification
- [ ] Confirm Ruby `4.0.10+` with YJIT enabled (`ruby -e 'puts "#{RUBY_VERSION} yjit=#{RubyVM::YJIT.enabled?}"'`) and `bin/ci` passes without Brakeman exclusions.
- [ ] Generate and store a strong `SECRET_KEY_BASE` (`bin/rails secret`) in `.kamal/secrets` or `.env`.
- [ ] Confirm `MERCADO_PAGO_MOCK=false` in production.

## 3. Litestream Continuous SQLite Backups
- [ ] Provision an S3-compatible bucket (Cloudflare R2, Backblaze B2, or AWS S3).
- [ ] Export `LITESTREAM_BUCKET`, `LITESTREAM_ENDPOINT`, `LITESTREAM_REGION`, `LITESTREAM_ACCESS_KEY_ID`, and `LITESTREAM_SECRET_ACCESS_KEY`.
- [ ] Start the backup sidecar:
  ```bash
  docker compose --profile backup up -d
  docker compose logs -f litestream
  ```
- [ ] Run a restore drill into `/tmp/restore-test.sqlite3` before launch:
  ```bash
  docker compose run --rm --entrypoint litestream litestream \
    restore -config /etc/litestream.yml -o /tmp/restore-test.sqlite3 /rails/storage/production.sqlite3
  ```

## 4. Mercado Pago Live Smoke Test
- [ ] Set `MERCADO_PAGO_ACCESS_TOKEN`, `MERCADO_PAGO_PUBLIC_KEY`, `MERCADO_PAGO_POS_ID`, `MERCADO_PAGO_WEBHOOK_SECRET`, and `MERCADO_PAGO_NOTIFICATION_URL=https://<domain>/webhooks/mercado_pago`.
- [ ] Create a \$10 ARS Dynamic QR order in Caja, pay with a real wallet (Mercado Pago / MODO), and confirm:
  - [ ] Webhook signature verification succeeds (`200 OK`).
  - [ ] Order transitions to `approved` and updates `/sales`.
- [ ] Test Plan Comercio checkout (`POST /billing/checkout`) and verify `Billing::PlanActivator` upgrades the store.

## 5. ARCA (ex AFIP) *Homologación* → *Producción* Smoke Test
- [ ] In `/fiscal`, configure a test CUIT, Punto de Venta, and `arca_environment = homologacion`.
- [ ] Download the CSR from `/fiscal`, upload the `.crt` issued by ARCA WSASS, and run **Probar conexión**.
- [ ] Emit 1 test Factura C and 1 Nota de Crédito C and verify CAE + QR SVG (`/factura/:token` and `/invoices/:id/thermal`).
- [ ] Switch to `produccion` only after validating the real CUIT certificate and Punto de Venta with the merchant's accountant (*contador*).

## 6. Legal, Privacy & Multi-User Sanity
- [ ] Verify `/terminos` and `/privacidad` render cleanly and are linked from `/hola`, `/signup`, and `/billing`.
- [ ] Verify `owner` can create/disable a `cashier` login in `/user/edit` and that `cashier` is blocked from `/fiscal`, `/billing`, and account closure.

## 7. OSS Telemetry & Grafana Observability (Optional)
- [ ] Start Prometheus, Loki, Promtail, and Grafana locally or via SSH tunnel:
  ```bash
  docker compose --profile observability up -d
  ```
- [ ] Open Grafana at `http://127.0.0.1:3001` (default user `admin`, override password via `GRAFANA_ADMIN_PASSWORD`) and inspect the **Fidecard Pagos — Rails & Telemetry** dashboard (HTTP rate, 5xx errors, p95 latency, and live JSON logs).
- [ ] If exposing `/metrics` beyond the Docker network, set `METRICS_TOKEN` in `.env` and configure Prometheus `bearer_token`.
