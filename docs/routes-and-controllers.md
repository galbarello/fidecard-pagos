# Routes & Controllers

All HTTP routes are defined in `config/routes.rb`. All authenticated endpoints enforce row-level multi-tenancy via `current_store`.

---

## Endpoint Reference

### Application, Health & PWA

| Method | Path | Controller#Action | Named Route | Auth Required | Description |
| --- | --- | --- | --- | --- | --- |
| `GET` | `/` | `orders#new` | `root` | Yes | Quick-charge POS terminal (QR Interoperable, Transferencia, Apple/Google Pay, Tarjeta MP) |
| `GET` | `/up` | `rails/health#show` | `rails_health_check` | No | Liveness health check (`200 OK`) |
| `GET` | `/manifest` | `rails/pwa#manifest` | `pwa_manifest` | No | Web App Manifest (`application/json`) |
| `GET` | `/service-worker` | `rails/pwa#service_worker` | `pwa_service_worker` | No | PWA service worker (`text/javascript`) |

### Authentication & Merchant Accounts (`SessionsController`, `UsersController`)

| Method | Path | Controller#Action | Named Route | Auth Required | Description |
| --- | --- | --- | --- | --- | --- |
| `GET` | `/login` | `sessions#new` | `login` | No | Login form |
| `POST` | `/sessions` | `sessions#create` | `sessions` | No (Rate-limited) | Authenticates `login` + `password` with `reset_session` & timing-safe comparison |
| `GET` / `DELETE` | `/logout` | `sessions#destroy` | `logout` | No | Resets session and redirects to `/` |
| `GET` | `/signup` | `users#new` | `signup` | No | Merchant registration form (auto-creates `Store`) |
| `POST` | `/users` | `users#create` | `users` | No (Rate-limited) | Creates user & store, signs in |
| `GET` | `/user/edit` | `users#edit` | `edit_current_user` | Yes | Edits `current_user` profile & store Alias/CVU transfer details |
| `PATCH` / `PUT` | `/users/:id` | `users#update` | `user` | Yes | Updates `current_user` & store transfer settings |

### Payment Processing (`OrdersController`)

| Method | Path | Controller#Action | Named Route | Auth Required | Description |
| --- | --- | --- | --- | --- | --- |
| `GET` | `/orders/new` | `orders#new` | `new_order` | Yes | Renders quick-charge POS form |
| `POST` | `/orders` | `orders#create` | `orders` | Yes | Creates order (with server-authoritative catalog pricing on `order_items`), executes `Order#purchase`, redirects to `/orders/:id` |
| `GET` | `/orders/:id` | `orders#show` | `order` | Yes | Displays QR code, Transferencia Alias/CVU screen, Express Wallet QR/WhatsApp screen, pending slip, or LCD receipt |
| `GET` | `/orders/:id/status` | `orders#status` | `status_order` | Yes | Refreshes & returns JSON order status for live POS polling |
| `POST` | `/orders/:id/cancel` | `orders#cancel` | `cancel_order` | Yes | Cancels an active Dynamic QR, Transferencia, or Express Wallet order |
| `POST` | `/orders/:id/confirm_transfer` | `orders#confirm_transfer` | `confirm_transfer_order` | Yes | Confirms receipt of a bank/wallet transfer, approving the order and deducting stock once |
| `POST` | `/orders/:id/simulate` | `orders#simulate` | `simulate_order` | Yes | Simulates QR/pending outcome (enabled only in `MERCADO_PAGO_MOCK` mode; `403` otherwise) |

### Public Customer Checkout & Webhooks (`Public::CheckoutsController`, `Webhooks::MercadoPagoController`)

| Method | Path | Controller#Action | Named Route | Auth Required | Description |
| --- | --- | --- | --- | --- | --- |
| `GET` | `/pay/:token` | `public/checkouts#show` | `public_checkout` | No | Unauthenticated customer checkout page (Apple Pay / Google Pay) scoped to a single unexpired order |
| `POST` | `/pay/:token/confirm` | `public/checkouts#confirm` | `confirm_public_checkout` | No (Rate-limited) | Confirms customer wallet payment (offline mock simulator; live Stripe tracked in RFC-001) |
| `POST` | `/webhooks/mercado_pago` | `webhooks/mercado_pago#create` | `webhooks_mercado_pago` | HMAC-SHA256 (Rate-limited) | Reconciles `payment` and `order` notifications after verifying `X-Signature` (`401` if invalid) |

### Product Catalog (`ProductsController`)

| Method | Path | Controller#Action | Named Route | Auth Required | Description |
| --- | --- | --- | --- | --- | --- |
| `GET` | `/products` | `products#index` | `products` | Yes | Paginated, searchable store product catalog (`?q=...&page=...`) |
| `GET` | `/products/new` | `products#new` | `new_product` | Yes | New product form with rear-camera photo capture & EAN scanner |
| `POST` | `/products` | `products#create` | `products` | Yes | Creates a product (`422` on error) |
| `GET` | `/products/:id` | `products#show` | `product` | Yes | Shows product details, photo, and current stock |
| `GET` | `/products/:id/edit` | `products#edit` | `edit_product` | Yes | Edit product form |
| `PATCH` / `PUT` | `/products/:id` | `products#update` | `product` | Yes | Updates a product (`422` on error) |
| `DELETE` | `/products/:id` | `products#destroy` | `product` | Yes | Deletes a product |
| `GET` | `/products/lookup` | `products#lookup` | `lookup_products` | Yes | JSON lookup by `?ean=...` for live scanner-to-cart (`200` / `404`) |

### Mobile Cashier, Stock & Daily Register (`CashierController`, `StockController`, `SalesController`)

| Method | Path | Controller#Action | Named Route | Auth Required | Description |
| --- | --- | --- | --- | --- | --- |
| `GET` | `/cashier` | `cashier#show` | `cashier` | Yes | Mobile scan-to-cart cashier with Efectivo (*vuelto*), QR Interoperable, Transferencia, and Apple/Google Pay checkout |
| `GET` | `/stock` | `stock#index` | `stock` | Yes | Paginated live stock overview, low-stock alerts, quick restock/adjust forms, and movement ledger |
| `POST` | `/stock/adjust` | `stock#adjust` | `adjust_stock` | Yes | Records an atomic `StockMovement` (`restock` or `adjustment`) by `product_id` or `ean` |
| `GET` | `/sales` | `sales#index` | `sales` | Yes | Daily register summary (`?date=YYYY-MM-DD&page=...`), payment-method breakdown, and receipt links |

### Customer Fidelization, Accelerators & Digital Card (`CustomersController`, `LoyaltyController`, `Public::LoyaltyCardsController`)

| Method | Path | Controller#Action | Named Route | Auth Required | Description |
| --- | --- | --- | --- | --- | --- |
| `GET` | `/customers` | `customers#index` | `customers` | Yes | Paginated, searchable customer directory (name, WhatsApp, DNI, `FID-` code, social handles) |
| `GET` / `POST` | `/customers/new`, `/customers` | `customers#new`, `#create` | `new_customer` | Yes | Register frequent customer with Instagram/Facebook/TikTok handles (HTML & JSON quick-add) |
| `GET` | `/customers/lookup` | `customers#lookup` | `lookup_customers` | Yes | JSON lookup by `loyalty_code`, `phone`, or search query for `/cashier` |
| `POST` | `/customers/:id/adjust_points` | `customers#adjust_points` | `adjust_points_customer` | Yes | Atomic manual points adjustment (`LoyaltyTransaction.record!`) |
| `GET` | `/loyalty` | `loyalty#index` | `loyalty` | Yes | Store base loyalty settings & accelerator rules management (presets + custom builder) |
| `PATCH` | `/loyalty/settings` | `loyalty#update_settings` | `loyalty_settings` | Yes | Update store earn rate, point value, and max discount % cap |
| `POST` | `/loyalty/rules` | `loyalty#create_rule` | `loyalty_rules` | Yes | Create quantity, day-of-week, payment-method, or visit-milestone accelerator |
| `POST` / `DELETE` | `/loyalty/rules/:id/toggle`, `/loyalty/rules/:id` | `loyalty#toggle_rule`, `#destroy_rule` | `toggle_loyalty_rule` | Yes | Pause/activate or delete an accelerator rule |
| `POST` | `/cashier/loyalty_preview` | `cashier#loyalty_preview` | `cashier_loyalty_preview` | Yes | Live JSON calculation of best matching accelerators, discounts, and points to earn |
| `GET` | `/fidelidad/:code` | `public/loyalty_cards#show` | `public_loyalty_card` | No | Public customer digital loyalty card with scannable QR, points balance, active promos, and history |

### Factura Digital (ARCA) & Monotributo (`FiscalController`, `InvoicesController`, `Public::InvoicesController`)

| Method | Path | Controller#Action | Named Route | Auth Required | Description |
| --- | --- | --- | --- | --- | --- |
| `GET` | `/fiscal` | `fiscal#index` | `fiscal` | Yes | Rolling 12-month Monotributo gauge, sensible limit alerts, and store fiscal profile form |
| `PATCH` | `/fiscal/settings` | `fiscal#update_settings` | `fiscal_settings` | Yes | Updates CUIT (Modulo-11), tax condition, Monotributo category, Punto de Venta, and alert thresholds |
| `GET` | `/invoices` | `invoices#index` | `invoices` | Yes | Paginated list of authorized Factura C and Nota de Crédito C vouchers for the store |
| `POST` | `/invoices` | `invoices#create` | `invoices` | Yes | Emits Factura C for an approved order (with Monotributo exclusion-risk confirmation check) |
| `GET` | `/invoices/:id` | `invoices#show` | `invoice` | Yes | Displays invoice with CAE, official ARCA QR, WhatsApp share link, and Nota de Crédito C button |
| `POST` | `/invoices/:id/credit_note` | `invoices#credit_note` | `credit_note_invoice` | Yes | Emits Nota de Crédito C linked to an authorized Factura C (subtracts from rolling 12m Monotributo total) |
| `GET` | `/factura/:token` | `public/invoices#show` | `public_invoice` | No | Unauthenticated printable Factura C / Nota de Crédito C with official ARCA RG 4892/2020 QR |
