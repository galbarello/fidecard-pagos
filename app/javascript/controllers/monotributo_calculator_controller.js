import { Controller } from "@hotwired/stimulus"

// Interactive public ARCA Monotributo 12-month category & exclusion calculator.
export default class extends Controller {
  static values = {
    scales: Object,
    shareUrl: String
  }

  static targets = [
    "category",
    "revenue",
    "activity",
    "unitPrice",
    "categoryLimit",
    "categoryPct",
    "progressBar",
    "remaining",
    "suggestedCategory",
    "statusBanner",
    "statusTitle",
    "statusMessage",
    "whatsappShare"
  ]

  connect() {
    this.calculate()
  }

  calculate() {
    const categories = this.scalesValue?.categories || {}
    const orderedCodes = Object.keys(categories)
    const selectedCode = this.categoryTarget.value || "C"
    const revenue = Math.max(0, parseFloat(this.revenueTarget.value) || 0)
    const activity = this.activityTarget.value || "goods"
    const unitPrice = Math.max(0, parseFloat(this.unitPriceTarget.value) || 0)

    const limit = Number(categories[selectedCode] || 0)
    const topCode = orderedCodes[orderedCodes.length - 1] || "K"
    const topLimit = Number(categories[topCode] || 0)
    const maxUnitGoods = Number(this.scalesValue?.max_unit_price_goods || 0)

    const pct = limit > 0 ? Math.round((revenue / limit) * 1000) / 10 : 0
    const remaining = limit - revenue
    const suggested = orderedCodes.find((code) => Number(categories[code]) >= revenue) || "Régimen General (Exclusión)"
    const unitExceeded = activity === "goods" && maxUnitGoods > 0 && unitPrice > maxUnitGoods

    this.categoryLimitTarget.textContent = this.formatArs(limit)
    this.categoryPctTarget.textContent = `${pct}%`
    this.progressBarTarget.style.width = `${Math.min(pct, 100)}%`
    this.remainingTarget.textContent = remaining >= 0
      ? this.formatArs(remaining)
      : `Excedido por ${this.formatArs(Math.abs(remaining))}`
    this.suggestedCategoryTarget.textContent = suggested === "Régimen General (Exclusión)"
      ? suggested
      : `Categoría ${suggested}`

    this.updateStatus(selectedCode, pct, remaining, revenue > topLimit, topCode, unitExceeded, maxUnitGoods)
    this.updateShareLink(selectedCode, pct, suggested)
  }

  updateStatus(code, pct, remaining, excluded, topCode, unitExceeded, maxUnitGoods) {
    const banner = this.statusBannerTarget
    const bar = this.progressBarTarget

    banner.classList.remove("border-emerald-200", "bg-trust-50", "text-emerald-950", "border-amber-300", "bg-amber-50", "text-amber-950", "border-rose-300", "bg-rose-50", "text-rose-950")
    bar.classList.remove("bg-emerald-600", "bg-amber-500", "bg-rose-600")

    if (excluded || unitExceeded) {
      banner.classList.add("border-rose-300", "bg-rose-50", "text-rose-950")
      bar.classList.add("bg-rose-600")
      this.statusTitleTarget.textContent = "Riesgo de exclusión al Régimen General"
      this.statusMessageTarget.textContent = unitExceeded
        ? `El precio unitario supera el tope de bienes (${this.formatArs(maxUnitGoods)}). Revisalo con tu contador antes de emitir.`
        : `Superaste el tope máximo de Categoría ${topCode}. Activá alertas automáticas en Fidecard para anticiparte.`
    } else if (remaining < 0 || pct >= 90) {
      banner.classList.add("border-amber-300", "bg-amber-50", "text-amber-950")
      bar.classList.add("bg-amber-500")
      this.statusTitleTarget.textContent = remaining < 0
        ? `Superaste el tope de Categoría ${code}`
        : `Estás al ${pct}% del tope de Categoría ${code}`
      this.statusMessageTarget.textContent = remaining < 0
        ? "En la próxima ventana de recategorización ARCA (Ene/Jul) deberías pasar a la categoría sugerida."
        : "Queda poco margen en tu categoría actual. Fidecard te avisa en tiempo real antes de pasarte."
    } else {
      banner.classList.add("border-emerald-200", "bg-trust-50", "text-emerald-950")
      bar.classList.add("bg-emerald-600")
      this.statusTitleTarget.textContent = `Categoría ${code} en zona segura (${pct}%)`
      this.statusMessageTarget.textContent = "Tenés margen disponible dentro de tu categoría actual."
    }
  }

  updateShareLink(code, pct, suggested) {
    if (!this.hasWhatsappShareTarget) return
    const msg = `Calculé mi Monotributo (Cat. ${code} al ${pct}%, sugerida: ${suggested}) en Fidecard Pagos: ${this.shareUrlValue}`
    this.whatsappShareTarget.href = `https://wa.me/?text=${encodeURIComponent(msg)}`
  }

  formatArs(amount) {
    return `$${Math.round(amount).toLocaleString("es-AR")}`
  }
}
