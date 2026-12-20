import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["button"]
  static values = { text: String }

  async copy() {
    try {
      await navigator.clipboard.writeText(this.textValue)
      if (this.hasButtonTarget) {
        const original = this.buttonTarget.textContent
        this.buttonTarget.textContent = "¡Link copiado!"
        setTimeout(() => {
          this.buttonTarget.textContent = original
        }, 2000)
      }
    } catch (_) {
      window.prompt("Copiá este enlace de pago:", this.textValue)
    }
  }
}
