import { Controller } from "@hotwired/stimulus"

// Mobile Cashier (Caja) live cart controller:
// - Scan EAN or tap product tiles to add items
// - Shows low/zero-stock warning without blocking physical store sales
// - Supports Cash (with live vuelto calculator) and Mercado Pago Interoperable QR checkout
export default class extends Controller {
  static targets = [
    "search", "tile", "list", "empty", "count", "total", "hiddenFields",
    "providerInput", "providerBtn", "cashSection", "cashReceived", "changeOutput",
    "submitBtn", "feedback", "stockWarning"
  ]
  static values = {
    lookupUrl: { type: String, default: "/products/lookup" }
  }

  connect() {
    this.items = []
    this.provider = "cash"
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
    if (this.hasCashReceivedTarget) this.cashReceivedTarget.value = ""
    this.render()
  }

  selectProvider(event) {
    event.preventDefault()
    this.provider = event.currentTarget.dataset.provider
    this.renderProvider()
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

  cartTotal() {
    return this.items.reduce((sum, i) => sum + i.unit_price * i.quantity, 0)
  }

  render() {
    const total = this.cartTotal()
    const totalQty = this.items.reduce((sum, i) => sum + i.quantity, 0)
    const hasLowStockWarning = this.items.some((i) => i.quantity > i.stock_quantity)

    this.countTarget.textContent = `${totalQty} ${totalQty === 1 ? "ítem" : "ítems"}`
    this.totalTarget.textContent = `$${total.toFixed(2)}`
    this.emptyTarget.classList.toggle("hidden", this.items.length > 0)
    this.submitBtnTarget.disabled = this.items.length === 0

    if (this.hasStockWarningTarget) {
      this.stockWarningTarget.classList.toggle("hidden", !hasLowStockWarning)
    }

    this.listTarget.innerHTML = this.items
      .map((item) => {
        const subtotal = (item.unit_price * item.quantity).toFixed(2)
        const overStock = item.quantity > item.stock_quantity
        return `
          <div class="flex items-center justify-between gap-2 rounded-xl border ${overStock ? "border-amber-300 bg-amber-50/70" : "border-slate-200 bg-slate-50"} px-3 py-2.5">
            <div class="min-w-0 flex-1">
              <p class="truncate text-sm font-semibold text-slate-900">${this.escapeHtml(item.name)}</p>
              <p class="text-xs text-slate-500">$${item.unit_price.toFixed(2)} c/u · Subtotal: <strong class="text-slate-800">$${subtotal}</strong>${overStock ? ' · <span class="text-amber-700 font-semibold">Supera stock</span>' : ""}</p>
            </div>
            <div class="flex items-center gap-1.5 shrink-0">
              <button type="button" data-id="${item.product_id}" data-action="cart#decrement" aria-label="Quitar uno" class="min-h-[38px] min-w-[38px] cursor-pointer rounded-lg border border-slate-300 bg-white text-base font-bold text-slate-700 hover:bg-slate-100">−</button>
              <span class="min-w-[24px] text-center text-sm font-bold text-slate-900">${item.quantity}</span>
              <button type="button" data-id="${item.product_id}" data-action="cart#increment" aria-label="Agregar uno" class="min-h-[38px] min-w-[38px] cursor-pointer rounded-lg border border-slate-300 bg-white text-base font-bold text-slate-700 hover:bg-slate-100">+</button>
            </div>
          </div>
        `
      })
      .join("")

    // Populate nested attributes hidden inputs for POST /orders
    const description = this.items.map((i) => `${i.quantity}x ${i.name}`).join(", ").slice(0, 200)
    this.hiddenFieldsTarget.innerHTML = [
      `<input type="hidden" name="order[amount]" value="${total.toFixed(2)}">`,
      `<input type="hidden" name="order[description]" value="${this.escapeHtml(description)}">`,
      ...this.items.flatMap((item, idx) => [
        `<input type="hidden" name="order[order_items_attributes][${idx}][product_id]" value="${item.product_id}">`,
        `<input type="hidden" name="order[order_items_attributes][${idx}][product_name]" value="${this.escapeHtml(item.name)}">`,
        `<input type="hidden" name="order[order_items_attributes][${idx}][ean]" value="${this.escapeHtml(item.ean)}">`,
        `<input type="hidden" name="order[order_items_attributes][${idx}][quantity]" value="${item.quantity}">`,
        `<input type="hidden" name="order[order_items_attributes][${idx}][unit_price]" value="${item.unit_price.toFixed(2)}">`
      ])
    ].join("")

    this.renderProvider()
    this.updateChange()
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
      this.submitBtnTarget.textContent =
        this.provider === "cash" ? "Cobrar en Efectivo" : "Cobrar con QR Interoperable"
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

  escapeHtml(str) {
    return String(str)
      .replaceAll("&", "&amp;")
      .replaceAll("<", "&lt;")
      .replaceAll(">", "&gt;")
      .replaceAll('"', "&quot;")
  }
}
