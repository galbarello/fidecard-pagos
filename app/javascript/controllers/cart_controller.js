import { Controller } from "@hotwired/stimulus"

// Mobile Cashier (Caja) live cart controller:
// - Scan EAN or tap product tiles to add items
// - Shows low/zero-stock warning without blocking physical store sales
// - Supports Cash (with live vuelto calculator) and Mercado Pago Interoperable QR checkout
export default class extends Controller {
  static targets = [
    "search", "tile", "list", "empty", "count", "total", "discountLine", "hiddenFields",
    "providerInput", "providerBtn", "cashSection", "cashReceived", "changeOutput",
    "submitBtn", "feedback", "stockWarning",
    "customerSearchBox", "customerSearch", "customerResults", "quickCustomerForm",
    "quickName", "quickPhone", "quickInstagram",
    "customerBanner", "customerName", "customerMeta", "loyaltyBadges", "redeemInput", "loyaltySummary"
  ]
  static values = {
    lookupUrl: { type: String, default: "/products/lookup" },
    customerLookupUrl: { type: String, default: "/customers/lookup" },
    customerCreateUrl: { type: String, default: "/customers" },
    loyaltyPreviewUrl: { type: String, default: "/cashier/loyalty_preview" }
  }

  connect() {
    this.items = []
    this.provider = "cash"
    this.customer = null
    this.loyaltyPreview = null
    this.render()
  }

  filter() {
    const q = (this.searchTarget.value || "").trim().toLowerCase()
    this.tileTargets.forEach((tile) => {
      const hay = `${tile.dataset.name} ${tile.dataset.ean} ${tile.dataset.category}`.toLowerCase()
      tile.classList.toggle("hidden", q.length > 0 && !hay.includes(q))
    })
  }

  addTile(event) {
    event.preventDefault()
    const el = event.currentTarget
    this.addItem({
      product_id: parseInt(el.dataset.id, 10),
      name: el.dataset.name,
      ean: el.dataset.ean || "",
      unit_price: parseFloat(el.dataset.price),
      stock_quantity: parseInt(el.dataset.stock, 10)
    })
  }

  async addByEan(event) {
    const ean = event.detail?.ean?.trim()
    if (!ean) return

    try {
      const res = await fetch(`${this.lookupUrlValue}?ean=${encodeURIComponent(ean)}`, {
        headers: { Accept: "application/json" }
      })
      if (!res.ok) {
        this.showFeedback(`Producto con EAN ${ean} no encontrado en el catálogo.`, true)
        return
      }
      const product = await res.json()
      this.addItem({
        product_id: product.id,
        name: product.name,
        ean: product.ean || "",
        unit_price: parseFloat(product.price),
        stock_quantity: parseInt(product.stock_quantity, 10)
      })
      this.showFeedback(`Agregado: ${product.name}`, false)
    } catch (_) {
      this.showFeedback("Error al buscar producto por EAN.", true)
    }
  }

  addItem(product) {
    const existing = this.items.find((i) => i.product_id === product.product_id)
    if (existing) {
      existing.quantity += 1
    } else {
      this.items.push({ ...product, quantity: 1 })
    }
    this.render()
  }

  increment(event) {
    const id = parseInt(event.currentTarget.dataset.id, 10)
    const item = this.items.find((i) => i.product_id === id)
    if (item) {
      item.quantity += 1
      this.render()
    }
  }

  decrement(event) {
    const id = parseInt(event.currentTarget.dataset.id, 10)
    const idx = this.items.findIndex((i) => i.product_id === id)
    if (idx === -1) return
    if (this.items[idx].quantity > 1) {
      this.items[idx].quantity -= 1
    } else {
      this.items.splice(idx, 1)
    }
    this.render()
  }

  clear(event) {
    if (event) event.preventDefault()
    this.items = []
    this.loyaltyPreview = null
    if (this.hasCashReceivedTarget) this.cashReceivedTarget.value = ""
    if (this.hasRedeemInputTarget) this.redeemInputTarget.value = "0"
    this.render()
  }

  selectProvider(event) {
    event.preventDefault()
    this.provider = event.currentTarget.dataset.provider
    this.renderProvider()
    this.refreshLoyaltyPreview()
  }

  // --- Customer Fidelization (Lookup, Quick-Add, Live Loyalty Preview) ---

  toggleQuickCustomer(event) {
    if (event) event.preventDefault()
    if (this.hasQuickCustomerFormTarget) {
      this.quickCustomerFormTarget.classList.toggle("hidden")
    }
  }

  async searchCustomer(event) {
    if (event) event.preventDefault()
    if (!this.hasCustomerSearchTarget) return
    const q = this.customerSearchTarget.value.trim()
    if (!q) return

    try {
      const res = await fetch(`${this.customerLookupUrlValue}?q=${encodeURIComponent(q)}`, {
        headers: { Accept: "application/json" }
      })
      if (!res.ok) return
      const data = await res.json()
      const matches = data.customers || []
      if (matches.length === 1) {
        this.attachCustomer(matches[0])
      } else {
        this.renderCustomerResults(matches)
      }
    } catch (_) {
      this.showFeedback("Error al buscar cliente.", true)
    }
  }

  renderCustomerResults(matches) {
    if (!this.hasCustomerResultsTarget) return
    if (matches.length === 0) {
      const msg = document.createElement("p")
      msg.className = "text-xs text-slate-500 px-1"
      msg.textContent = "Sin coincidencias. Podés usar \"+ Cliente rápido\"."
      this.customerResultsTarget.replaceChildren(msg)
      return
    }

    const buttons = matches.map((c) => {
      const btn = document.createElement("button")
      btn.type = "button"
      btn.className = "w-full min-h-[42px] cursor-pointer rounded-xl border border-slate-200 bg-slate-50 px-3 py-2 text-left text-xs hover:bg-amber-50 hover:border-amber-300 flex items-center justify-between gap-2"
      const left = document.createElement("span")
      left.className = "font-semibold text-slate-900 truncate"
      left.textContent = `${c.name} (${c.phone})`
      const right = document.createElement("span")
      right.className = "font-bold text-amber-800 shrink-0"
      right.textContent = `${c.points_balance} pts`
      btn.append(left, right)
      btn.addEventListener("click", () => this.attachCustomer(c))
      return btn
    })
    this.customerResultsTarget.replaceChildren(...buttons)
  }

  async createQuickCustomer(event) {
    if (event) event.preventDefault()
    const name = this.hasQuickNameTarget ? this.quickNameTarget.value.trim() : ""
    const phone = this.hasQuickPhoneTarget ? this.quickPhoneTarget.value.trim() : ""
    const instagram = this.hasQuickInstagramTarget ? this.quickInstagramTarget.value.trim() : ""
    if (!name || !phone) {
      this.showFeedback("Completá Nombre y WhatsApp para registrar el cliente.", true)
      return
    }

    try {
      const res = await fetch(this.customerCreateUrlValue, {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          Accept: "application/json",
          "X-CSRF-Token": this.csrfToken()
        },
        body: JSON.stringify({
          customer: { name, phone, instagram_handle: instagram }
        })
      })
      const data = await res.json()
      if (!res.ok) {
        this.showFeedback((data.errors || ["No se pudo registrar el cliente."]).join(", "), true)
        return
      }
      if (this.hasQuickNameTarget) this.quickNameTarget.value = ""
      if (this.hasQuickPhoneTarget) this.quickPhoneTarget.value = ""
      if (this.hasQuickInstagramTarget) this.quickInstagramTarget.value = ""
      if (this.hasQuickCustomerFormTarget) this.quickCustomerFormTarget.classList.add("hidden")
      this.attachCustomer(data)
      this.showFeedback(`Cliente ${data.name} registrado y asociado.`, false)
    } catch (_) {
      this.showFeedback("Error al registrar cliente.", true)
    }
  }

  attachCustomer(customer) {
    this.customer = customer
    if (this.hasCustomerResultsTarget) this.customerResultsTarget.replaceChildren()
    if (this.hasCustomerSearchBoxTarget) this.customerSearchBoxTarget.classList.add("hidden")
    if (this.hasCustomerBannerTarget) this.customerBannerTarget.classList.remove("hidden")
    if (this.hasCustomerNameTarget) this.customerNameTarget.textContent = `${customer.name} · ${customer.loyalty_code}`
    if (this.hasCustomerMetaTarget) {
      this.customerMetaTarget.textContent = `${customer.points_balance} pts disponibles · ${customer.visits_count} visitas`
    }
    if (this.hasRedeemInputTarget) {
      this.redeemInputTarget.max = String(customer.points_balance)
      this.redeemInputTarget.value = "0"
    }
    this.refreshLoyaltyPreview()
  }

  clearCustomer(event) {
    if (event) event.preventDefault()
    this.customer = null
    this.loyaltyPreview = null
    if (this.hasCustomerBannerTarget) this.customerBannerTarget.classList.add("hidden")
    if (this.hasCustomerSearchBoxTarget) this.customerSearchBoxTarget.classList.remove("hidden")
    if (this.hasCustomerSearchTarget) this.customerSearchTarget.value = ""
    if (this.hasRedeemInputTarget) this.redeemInputTarget.value = "0"
    this.renderTotalsAndHiddenFields()
  }

  updateRedeem() {
    this.refreshLoyaltyPreview()
  }

  useMaxPoints(event) {
    if (event) event.preventDefault()
    if (this.customer && this.hasRedeemInputTarget) {
      this.redeemInputTarget.value = String(this.customer.points_balance)
      this.refreshLoyaltyPreview()
    }
  }

  async refreshLoyaltyPreview() {
    if (!this.customer || this.items.length === 0) {
      this.loyaltyPreview = null
      this.renderLoyaltyBadges()
      this.renderTotalsAndHiddenFields()
      return
    }

    const subtotal = this.cartSubtotal()
    const quantity = this.items.reduce((sum, i) => sum + i.quantity, 0)
    const pointsToRedeem = this.hasRedeemInputTarget ? parseInt(this.redeemInputTarget.value || "0", 10) || 0 : 0

    try {
      const res = await fetch(this.loyaltyPreviewUrlValue, {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          Accept: "application/json",
          "X-CSRF-Token": this.csrfToken()
        },
        body: JSON.stringify({
          customer_id: this.customer.id,
          subtotal: subtotal.toFixed(2),
          quantity: quantity,
          payment_provider: this.provider,
          points_to_redeem: pointsToRedeem
        })
      })
      if (!res.ok) return
      this.loyaltyPreview = await res.json()
      this.renderLoyaltyBadges()
      this.renderTotalsAndHiddenFields()
    } catch (_) {
      // Fall back silently to base subtotal
    }
  }

  renderLoyaltyBadges() {
    if (this.hasLoyaltyBadgesTarget) {
      const rules = this.loyaltyPreview?.applied_rules || []
      const nodes = rules.map((r) => {
        const span = document.createElement("span")
        span.className = "rounded-full bg-amber-200/80 px-2.5 py-0.5 text-[11px] font-bold text-amber-950"
        span.textContent = `${r.name} (${r.reward})`
        return span
      })
      this.loyaltyBadgesTarget.replaceChildren(...nodes)
    }

    if (this.hasLoyaltySummaryTarget) {
      if (this.loyaltyPreview) {
        const parts = []
        if (this.loyaltyPreview.total_discount > 0) {
          parts.push(`Desc: -$${Number(this.loyaltyPreview.total_discount).toFixed(2)}`)
        }
        parts.push(`Suma: +${this.loyaltyPreview.points_earned} pts`)
        this.loyaltySummaryTarget.textContent = parts.join(" · ")
      } else {
        this.loyaltySummaryTarget.textContent = ""
      }
    }
  }

  csrfToken() {
    return document.querySelector('meta[name="csrf-token"]')?.getAttribute("content") || ""
  }

  setExactCash(event) {
    event.preventDefault()
    if (this.hasCashReceivedTarget) {
      this.cashReceivedTarget.value = this.cartTotal().toFixed(2)
      this.updateChange()
    }
  }

  addCashBill(event) {
    event.preventDefault()
    const bill = parseFloat(event.currentTarget.dataset.amount || "0")
    if (this.hasCashReceivedTarget) {
      const current = parseFloat(this.cashReceivedTarget.value || "0") || 0
      this.cashReceivedTarget.value = (current + bill).toFixed(2)
      this.updateChange()
    }
  }

  updateChange() {
    if (!this.hasChangeOutputTarget) return
    const total = this.cartTotal()
    const received = parseFloat(this.cashReceivedTarget?.value || "")
    if (isNaN(received) || this.cashReceivedTarget?.value === "") {
      this.changeOutputTarget.textContent = "Vuelto: $0.00 (pago exacto)"
      this.changeOutputTarget.classList.remove("text-rose-700")
      this.changeOutputTarget.classList.add("text-emerald-700")
      return
    }
    const diff = received - total
    if (diff < 0) {
      this.changeOutputTarget.textContent = `Faltan $${Math.abs(diff).toFixed(2)}`
      this.changeOutputTarget.classList.remove("text-emerald-700")
      this.changeOutputTarget.classList.add("text-rose-700")
    } else {
      this.changeOutputTarget.textContent = `Vuelto: $${diff.toFixed(2)}`
      this.changeOutputTarget.classList.remove("text-rose-700")
      this.changeOutputTarget.classList.add("text-emerald-700")
    }
  }

  cartSubtotal() {
    return this.items.reduce((sum, i) => sum + i.unit_price * i.quantity, 0)
  }

  cartTotal() {
    if (this.loyaltyPreview && typeof this.loyaltyPreview.net_amount === "number") {
      return this.loyaltyPreview.net_amount
    }
    return this.cartSubtotal()
  }

  render() {
    const totalQty = this.items.reduce((sum, i) => sum + i.quantity, 0)
    const hasLowStockWarning = this.items.some((i) => i.quantity > i.stock_quantity)

    this.countTarget.textContent = `${totalQty} ${totalQty === 1 ? "ítem" : "ítems"}`
    this.emptyTarget.classList.toggle("hidden", this.items.length > 0)
    this.submitBtnTarget.disabled = this.items.length === 0

    if (this.hasStockWarningTarget) {
      this.stockWarningTarget.classList.toggle("hidden", !hasLowStockWarning)
    }

    this.listTarget.replaceChildren(...this.items.map((item) => this.buildCartRow(item)))

    this.renderTotalsAndHiddenFields()
    this.renderProvider()
    if (this.customer) {
      this.refreshLoyaltyPreview()
    }
  }

  renderTotalsAndHiddenFields() {
    const total = this.cartTotal()
    const discount = this.loyaltyPreview ? Number(this.loyaltyPreview.total_discount || 0) : 0

    this.totalTarget.textContent = `$${total.toFixed(2)}`
    if (this.hasDiscountLineTarget) {
      if (discount > 0) {
        this.discountLineTarget.textContent = `Ahorro fidelidad: -$${discount.toFixed(2)}`
        this.discountLineTarget.classList.remove("hidden")
      } else {
        this.discountLineTarget.classList.add("hidden")
      }
    }

    const description = this.items.map((i) => `${i.quantity}x ${i.name}`).join(", ").slice(0, 200)
    const hiddenInputs = [
      this.buildHiddenInput("order[amount]", total.toFixed(2)),
      this.buildHiddenInput("order[description]", description),
      ...this.items.flatMap((item, idx) => [
        this.buildHiddenInput(`order[order_items_attributes][${idx}][product_id]`, String(item.product_id)),
        this.buildHiddenInput(`order[order_items_attributes][${idx}][product_name]`, item.name),
        this.buildHiddenInput(`order[order_items_attributes][${idx}][ean]`, item.ean),
        this.buildHiddenInput(`order[order_items_attributes][${idx}][quantity]`, String(item.quantity)),
        this.buildHiddenInput(`order[order_items_attributes][${idx}][unit_price]`, item.unit_price.toFixed(2))
      ])
    ]

    if (this.customer) {
      const redeemPts = this.loyaltyPreview
        ? this.loyaltyPreview.points_redeemed
        : (this.hasRedeemInputTarget ? parseInt(this.redeemInputTarget.value || "0", 10) || 0 : 0)
      hiddenInputs.push(this.buildHiddenInput("order[customer_id]", String(this.customer.id)))
      hiddenInputs.push(this.buildHiddenInput("order[points_redeemed]", String(redeemPts)))
    }

    this.hiddenFieldsTarget.replaceChildren(...hiddenInputs)
    this.updateChange()
  }

  buildCartRow(item) {
    const subtotal = (item.unit_price * item.quantity).toFixed(2)
    const overStock = item.quantity > item.stock_quantity

    const row = document.createElement("div")
    row.className = `flex items-center justify-between gap-2 rounded-xl border ${overStock ? "border-amber-300 bg-amber-50/70" : "border-slate-200 bg-slate-50"} px-3 py-2.5`

    const info = document.createElement("div")
    info.className = "min-w-0 flex-1"

    const title = document.createElement("p")
    title.className = "truncate text-sm font-semibold text-slate-900"
    title.textContent = item.name

    const meta = document.createElement("p")
    meta.className = "text-xs text-slate-500"
    meta.append(document.createTextNode(`$${item.unit_price.toFixed(2)} c/u · Subtotal: `))

    const strong = document.createElement("strong")
    strong.className = "text-slate-800"
    strong.textContent = `$${subtotal}`
    meta.append(strong)

    if (overStock) {
      meta.append(document.createTextNode(" · "))
      const warn = document.createElement("span")
      warn.className = "text-amber-700 font-semibold"
      warn.textContent = "Supera stock"
      meta.append(warn)
    }

    info.append(title, meta)

    const controls = document.createElement("div")
    controls.className = "flex items-center gap-1.5 shrink-0"

    const decBtn = this.buildQtyButton(item.product_id, "cart#decrement", "Quitar uno", "−")
    const qtySpan = document.createElement("span")
    qtySpan.className = "min-w-[24px] text-center text-sm font-bold text-slate-900"
    qtySpan.textContent = String(item.quantity)
    const incBtn = this.buildQtyButton(item.product_id, "cart#increment", "Agregar uno", "+")

    controls.append(decBtn, qtySpan, incBtn)
    row.append(info, controls)
    return row
  }

  buildQtyButton(productId, action, ariaLabel, symbol) {
    const btn = document.createElement("button")
    btn.type = "button"
    btn.dataset.id = String(productId)
    btn.dataset.action = action
    btn.setAttribute("aria-label", ariaLabel)
    btn.className = "min-h-[38px] min-w-[38px] cursor-pointer rounded-lg border border-slate-300 bg-white text-base font-bold text-slate-700 hover:bg-slate-100"
    btn.textContent = symbol
    return btn
  }

  buildHiddenInput(name, value) {
    const input = document.createElement("input")
    input.type = "hidden"
    input.name = name
    input.value = value
    return input
  }

  renderProvider() {
    if (this.hasProviderInputTarget) {
      this.providerInputTarget.value = this.provider
    }
    this.providerBtnTargets.forEach((btn) => {
      const selected = btn.dataset.provider === this.provider
      btn.classList.toggle("bg-blue-600", selected)
      btn.classList.toggle("text-white", selected)
      btn.classList.toggle("border-blue-600", selected)
      btn.classList.toggle("bg-white", !selected)
      btn.classList.toggle("text-slate-700", !selected)
      btn.classList.toggle("border-slate-300", !selected)
    })
    if (this.hasCashSectionTarget) {
      this.cashSectionTarget.classList.toggle("hidden", this.provider !== "cash")
    }
    if (this.hasSubmitBtnTarget) {
      if (this.provider === "cash") {
        this.submitBtnTarget.textContent = "Cobrar en Efectivo"
      } else if (this.provider === "transfer") {
        this.submitBtnTarget.textContent = "Cobrar por Transferencia"
      } else if (this.provider === "express_wallet") {
        this.submitBtnTarget.textContent = "Cobrar con Apple / Google Pay"
      } else {
        this.submitBtnTarget.textContent = "Cobrar con QR Interoperable"
      }
    }
  }

  showFeedback(msg, isError) {
    if (!this.hasFeedbackTarget) return
    this.feedbackTarget.textContent = msg
    this.feedbackTarget.classList.remove("hidden", "bg-emerald-50", "text-emerald-800", "border-emerald-200", "bg-rose-50", "text-rose-800", "border-rose-200")
    if (isError) {
      this.feedbackTarget.classList.add("bg-rose-50", "text-rose-800", "border-rose-200")
    } else {
      this.feedbackTarget.classList.add("bg-emerald-50", "text-emerald-800", "border-emerald-200")
    }
  }
}
