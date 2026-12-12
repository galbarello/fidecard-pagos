# Payment Workflow

The primary workflow of **Fidecard Pagos** is processing card payments from the merchant POS screen (`/` → `OrdersController#new`).

---

## Transaction State Machine

```mermaid
stateDiagram-v2
    [*] --> FormReady: GET / (OrdersController#new)
    FormReady --> CardLookup: POST /orders (commit=Validar)
    CardLookup --> FormReady: Render form (populated or cleared cardholder)
    FormReady --> ValidatingOrder: POST /orders (Procesar)
    ValidatingOrder --> FormReady: Validation failed (422 Unprocessable Content)
    ValidatingOrder --> CallingGateway: Order saved in SQLite
    CallingGateway --> RecordingTransaction: GATEWAY.purchase response
    RecordingTransaction --> ApprovedReceipt: response.success? == true
    RecordingTransaction --> FailureReceipt: response.success? == false / ActiveMerchantError
    ApprovedReceipt --> FormReady: Click "Nueva Compra" (GET /)
    FailureReceipt --> FormReady: Click "Nueva Compra" (GET /)
```

---

## Step-by-Step Execution

### 1. Card Pre-Validation (`Validar`)

On `app/views/orders/new.html.erb`, the merchant can type a card number (`order[card_number]`) and click **Validar**:

1. The form posts `POST /orders` with `commit=Validar`.
2. `OrdersController#create` builds an unsaved `Order` from permitted parameters and queries `Card.find_by(card_number: @order.card_number)`.
3. If a matching `Card` exists, `@order.first_name`, `@order.last_name`, and `@order.card_expires_on` are copied from the `Card` record; otherwise those fields are cleared to `nil`.
4. The controller re-renders `orders/new` (`200 OK`) with the updated values so the merchant can complete the amount, card brand, installments (`finana`, 1–36), and PIN (`card_verification`).

### 2. Order Validation & Persistence (`Procesar`)

When the merchant clicks **Procesar**:

1. `OrdersController#create` initializes `@order = Order.new(order_params)` and sets `@order.ip_address = request.remote_ip`.
2. `@order.save` validates:
   - `card_number` is present (virtual attribute — not written to `orders` table).
   - `card_verification` is present and 3–4 characters long (virtual attribute — not written to `orders` table).
   - `amount` is present and numeric.
3. If validation fails, `orders/new` is re-rendered with HTTP status `422 Unprocessable Content`, displaying Spanish error messages via `f.error_messages`.

### 3. ActiveMerchant Gateway Call

Once `@order` is saved, `OrdersController#create` invokes `@order.purchase`:

```mermaid
sequenceDiagram
    participant Order
    participant CC as ActiveMerchant::Billing::CreditCard
    participant GW as ::GATEWAY
    participant Tx as OrderTransaction

    Order->>CC: new(brand, number, verification_value, month, year, first_name, last_name)
    Order->>Order: price_in_cents = (amount * 100).round
    Order->>GW: purchase(price_in_cents, credit_card, purchase_options)
    GW-->>Order: ActiveMerchant::Billing::Response
    Order->>Tx: transactions.create!(action: "purchase", amount: price_in_cents, response: response)
    Tx-->>Order: Saved audit row (success, authorization, message, YAML params)
```

- **Gateway Configuration (`config/initializers/active_merchant.rb`):**
  - `ActiveMerchant::Billing::Base.mode = :test`
  - **Test environment (`Rails.env.test?`):** `ActiveMerchant::Billing::BogusGateway.new`
    - Card number `"1"` → forced approval (`success? == true`)
    - Card number `"2"` → forced decline (`success? == false`)
  - **Development / Production:** `ActiveMerchant::Billing::PaypalGateway.new` configured with `ENV["paypal_login"]`, `ENV["paypal_pass"]`, and `ENV["paypal_signature"]`.
- **Error Resilience:** `OrderTransaction#response=` rescues `ActiveMerchant::ActiveMerchantError` and persists `success: false`, `authorization: nil`, `message: e.message`, and `params: {}`.

### 4. Receipt Rendering

- **Approved (`orders/success.html.erb`):** Displays `"Transaccion Aprobada"` inside a `.lcddisplay.dotmatrix` styled receipt panel showing the merchant store name (`current_user.comercio`), transaction status message, order ID, operation type, amount in cents, authorization code, and gateway parameters, plus a **Nueva Compra** button (`GET /`).
- **Declined (`orders/failure.html.erb`):** Displays `"Error en el proceso"` with the failed `OrderTransaction` details and a **Nueva Compra** button (`GET /`).
