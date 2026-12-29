import { Controller } from "@hotwired/stimulus"

// Switches between POS payment modes (mercado_pago_qr, transfer, express_wallet, cash).
export default class extends Controller {
  static targets = ["tab", "panel"]
  static values = { active: String }

  connect() {
    this.show(this.activeValue || "mercado_pago_qr")
  }

  switch(event) {
    event.preventDefault()
    const mode = event.currentTarget.dataset.mode
    if (mode) this.show(mode)
  }

  show(mode) {
    this.activeValue = mode

    this.tabTargets.forEach((tab) => {
      const selected = tab.dataset.mode === mode
      tab.setAttribute("aria-selected", selected ? "true" : "false")
      tab.classList.toggle("bg-blue-600", selected)
      tab.classList.toggle("text-white", selected)
      tab.classList.toggle("shadow-xs", selected)
      tab.classList.toggle("text-slate-600", !selected)
      tab.classList.toggle("hover:text-slate-900", !selected)
    })

    this.panelTargets.forEach((panel) => {
      panel.classList.toggle("hidden", panel.dataset.mode !== mode)
    })
  }
}
