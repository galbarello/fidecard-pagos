# Routes & Controllers

All HTTP routes are defined in `config/routes.rb`.

---

## Endpoint Reference

### Application & Health

| Method | Path | Controller#Action | Named Route | Auth Required | Description |
| --- | --- | --- | --- | --- | --- |
| `GET` | `/` | `orders#new` | `root` | Yes | POS payment entry form |
| `GET` | `/up` | `rails/health#show` | `rails_health_check` | No | Liveness health check (`200 OK`) |

### Authentication (`SessionsController`)

| Method | Path | Controller#Action | Named Route | Auth Required | Description |
| --- | --- | --- | --- | --- | --- |
| `GET` | `/login` | `sessions#new` | `login` | No | Login form |
| `GET` | `/sessions/new` | `sessions#new` | `new_session` | No | Login form (RESTful alias) |
| `POST` | `/sessions` | `sessions#create` | `sessions` | No | Authenticates `params[:login]` + `params[:password]`; redirects to stored target or `/` (`422` on failure) |
| `GET` / `DELETE` | `/logout` | `sessions#destroy` | `logout` | No | Clears `session[:user_id]` and redirects to `/` |
| `DELETE` | `/sessions/:id` | `sessions#destroy` | `session` | No | RESTful logout alias |

### Merchant Accounts (`UsersController`)

| Method | Path | Controller#Action | Named Route | Auth Required | Description |
| --- | --- | --- | --- | --- | --- |
| `GET` | `/signup` | `users#new` | `signup` | No | Merchant registration form |
| `GET` | `/users/new` | `users#new` | `new_user` | No | Registration form alias |
| `POST` | `/users` | `users#create` | `users` | No | Creates user, signs them in, redirects to `/` (`422` on validation error) |
| `GET` | `/user/edit` | `users#edit` | `edit_current_user` | Yes | Edits `current_user` profile |
| `GET` | `/users/:id/edit` | `users#edit` | `edit_user` | Yes | Edits `current_user` profile |
| `PATCH` / `PUT` | `/users/:id` | `users#update` | `user` | Yes | Updates `current_user` profile and redirects to `/` (`422` on validation error) |

### Payment Processing (`OrdersController`)

| Method | Path | Controller#Action | Named Route | Auth Required | Description |
| --- | --- | --- | --- | --- | --- |
| `GET` | `/orders/new` | `orders#new` | `new_order` | Yes | Renders new payment order form |
| `POST` | `/orders` | `orders#create` | `orders` | Yes | If `commit == "Validar"`, looks up card and re-renders `new`; otherwise validates, saves, executes `Order#purchase`, and renders `success` or `failure` (`422` if invalid) |

| `GET` | `/orders/:id` | `orders#show` | `order` | Yes | Displays QR code, pending slip, or final LCD receipt based on order status |
| `GET` | `/orders/:id/status` | `orders#status` | `status_order` | Yes | Refreshes & returns JSON order status for live POS polling |
| `POST` | `/orders/:id/cancel` | `orders#cancel` | `cancel_order` | Yes | Cancels an active Dynamic QR order |
| `POST` | `/orders/:id/simulate` | `orders#simulate` | `simulate_order` | Yes | Simulates QR/pending outcome (enabled only in `MERCADO_PAGO_MOCK` mode; `403` otherwise) |

### Webhooks (`Webhooks::MercadoPagoController`)

| Method | Path | Controller#Action | Named Route | Auth Required | Description |
| --- | --- | --- | --- | --- | --- |
| `POST` | `/webhooks/mercado_pago` | `webhooks/mercado_pago#create` | `webhooks_mercado_pago` | HMAC-SHA256 | Reconciles `payment` and `order` notifications after verifying `X-Signature` (`401` if invalid) |

### Card Registry (`CardsController`)

Supports both **HTML** and **JSON** (`.json` or `Accept: application/json`) responses. All records are scoped to `Current.store`.

| Method | Path | Controller#Action | Named Route | Auth Required | Description |
| --- | --- | --- | --- | --- | --- |
| `GET` | `/cards` | `cards#index` | `cards` | Yes | Lists all registered cards for the current store |
| `GET` | `/cards/new` | `cards#new` | `new_card` | Yes | New card form |
| `POST` | `/cards` | `cards#create` | `cards` | Yes | Creates a card (`302` HTML / `201 Created` JSON; `422` on error) |
| `GET` | `/cards/:id` | `cards#show` | `card` | Yes | Shows a single card |
| `GET` | `/cards/:id/edit` | `cards#edit` | `edit_card` | Yes | Edit card form |
| `PATCH` / `PUT` | `/cards/:id` | `cards#update` | `card` | Yes | Updates a card (`302` HTML / `200 OK` JSON; `422` on error) |
| `DELETE` | `/cards/:id` | `cards#destroy` | `card` | Yes | Deletes a card (`302` HTML / `200 OK` JSON) |

### Product Catalog (`ProductsController`)

All products are isolated per store via `StoreScoped` and support rear-camera photos (Active Storage) and EAN barcode lookup.

| Method | Path | Controller#Action | Named Route | Auth Required | Description |
| --- | --- | --- | --- | --- | --- |
| `GET` | `/products` | `products#index` | `products` | Yes | Lists/searches store products (`?q=...`) |
| `GET` | `/products/new` | `products#new` | `new_product` | Yes | New product form with camera photo capture & EAN scanner |
| `POST` | `/products` | `products#create` | `products` | Yes | Creates a product (`422` on error) |
| `GET` | `/products/:id` | `products#show` | `product` | Yes | Shows product details, photo, and current stock |
| `GET` | `/products/:id/edit` | `products#edit` | `edit_product` | Yes | Edit product form |
| `PATCH` / `PUT` | `/products/:id` | `products#update` | `product` | Yes | Updates a product (`422` on error) |
| `DELETE` | `/products/:id` | `products#destroy` | `product` | Yes | Deletes a product |
| `GET` | `/products/lookup` | `products#lookup` | `lookup_products` | Yes | JSON lookup by `?ean=...` for live scanner-to-cart (`200` / `404`) |

### Mobile Cashier, Stock & Daily Register (`CashierController`, `StockController`, `SalesController`)

| Method | Path | Controller#Action | Named Route | Auth Required | Description |
| --- | --- | --- | --- | --- | --- |
| `GET` | `/cashier` | `cashier#show` | `cashier` | Yes | Mobile scan-to-cart cashier with Cash (*vuelto*) and Mercado Pago QR checkout |
| `GET` | `/stock` | `stock#index` | `stock` | Yes | Live stock overview, low-stock alerts, quick restock/adjust forms, and movement ledger |
| `POST` | `/stock/adjust` | `stock#adjust` | `adjust_stock` | Yes | Records an atomic `StockMovement` (`restock` or `adjustment`) by `product_id` or `ean` |
| `GET` | `/sales` | `sales#index` | `sales` | Yes | Daily register summary (`?date=YYYY-MM-DD`), payment-method breakdown, and receipt links |
