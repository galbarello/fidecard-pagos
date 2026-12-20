# Docker Deployment Guide

This Rails 8.1 application ships with a multi-stage production `Dockerfile`, `Thruster` HTTP/2 asset & proxy server (`bin/thrust`), `Docker Compose` (`compose.yaml`), and `Kamal` (`config/deploy.yml`) support.

## Architecture

- **Base image:** `ruby:4.0.6-slim` with `libjemalloc2` (`LD_PRELOAD`), `sqlite3`, and `curl`.
- **Runtime user:** non-root `rails` (`uid 1000`).
- **Web stack:** `bin/thrust` (HTTP/2, asset compression/caching, X-Sendfile) in front of Puma on container port `80`.
- **Entrypoint:** `bin/docker-entrypoint` automatically runs `bin/rails db:prepare` before starting the server.
- **Persistence:** Production SQLite database lives at `/rails/storage/production.sqlite3`. Always mount a persistent volume at `/rails/storage`.
- **Health check:** `GET /up` (`rails/health#show`).

---

## Option 1: Docker Compose (Single Server / Local Production Test)

1. Copy `.env.example` to `.env` and set a strong `SECRET_KEY_BASE` (generate with `bin/rails secret`):
   ```bash
   cp .env.example .env
   ```
2. Build and start the container:
   ```bash
   docker compose up -d --build
   ```
3. Verify the app is healthy:
   ```bash
   curl http://localhost:3000/up
   ```

Data is persisted in the `fidecard_storage` Docker volume.

---

## Option 2: Plain Docker CLI

```bash
docker build -t fidecard-pagos .

docker run -d \
  --name fidecard-pagos \
  --restart unless-stopped \
  -p 3000:80 \
  -v fidecard_storage:/rails/storage \
  -e SECRET_KEY_BASE="$(bin/rails secret)" \
  -e paypal_login="your_paypal_login" \
  -e paypal_pass="your_paypal_pass" \
  -e paypal_signature="your_paypal_signature" \
  fidecard-pagos
```

---

## Option 3: Kamal (Zero-Downtime Remote Server Deployment)

1. Update `servers.web` and `registry` (and optional `proxy.host` / `proxy.ssl`) in `config/deploy.yml`.
2. Export the required secrets (`KAMAL_REGISTRY_PASSWORD`, `SECRET_KEY_BASE`, `paypal_login`, `paypal_pass`, `paypal_signature`).
3. Bootstrap and deploy:
   ```bash
   bin/kamal setup
   ```
4. Subsequent deployments:
   ```bash
   bin/kamal deploy
   ```
5. Useful aliases:
   - `bin/kamal console` — open a production Rails console
   - `bin/kamal logs` — stream container logs
   - `bin/kamal dbc` — open SQLite console

---

## SQLite Backups & Disaster Recovery

Production stores both the SQLite database (`/rails/storage/production.sqlite3`) and Active Storage product photos inside the `fidecard_storage` volume.

### Online Hot Backup (`bin/backup-db`)

`bin/backup-db` uses `SQLite3::Backup` to create a consistent snapshot without stopping Puma (safe under WAL mode) and automatically prunes snapshots older than `BACKUP_KEEP_DAYS` (default `14`):

```bash
# Run inside the running Docker Compose container
docker compose exec web bin/backup-db

# Schedule daily at 03:00 via host cron (copying offsite with rclone/aws s3)
0 3 * * * docker compose -f /path/to/compose.yaml exec -T web bin/backup-db
```

### Restore Procedure

1. Stop the web container (`docker compose stop web`).
2. Copy the chosen snapshot over `/rails/storage/production.sqlite3` and remove stale `-wal`/`-shm` sidecar files.
3. Start the container (`docker compose start web`) and verify `GET /up`.

For continuous point-in-time replication to S3/Backblaze B2, run [Litestream](https://litestream.io/) as a sidecar mounting the same `fidecard_storage` volume.
