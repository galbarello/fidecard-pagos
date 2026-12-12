import { Controller } from "@hotwired/stimulus"

// Optional touch-friendly POS numeric keypad drawer for kiosk/tablet/desktop entry.
// Mobile browsers still use native inputmode="decimal" / "numeric" keyboards by default.
export default class extends Controller {
  static targets = ["drawer", "display", "label", "decimalKey"]

  connect() {
    this.activeInput = null
    this.decimalEnabled = false
    this.maxLength = null
    this.masked = false
  }

  open(event) {
    event.preventDefault()
    const trigger = event.currentTarget
    const selector = trigger.dataset.keypadInputSelector
    const input = selector ? document.querySelector(selector) : null
    if (!input) return

    this.activeInput = input
    this.decimalEnabled = trigger.dataset.keypadDecimal === "true"
    this.maxLength = trigger.dataset.keypadMaxLength ? parseInt(trigger.dataset.keypadMaxLength, 10) : null
    this.masked = input.type === "password"

    if (this.hasLabelTarget) {
      this.labelTarget.textContent = trigger.dataset.keypadTitle || "Teclado numérico"
    }
    if (this.hasDecimalKeyTarget) {
      this.decimalKeyTarget.classList.toggle("invisible", !this.decimalEnabled)
      this.decimalKeyTarget.disabled = !this.decimalEnabled
    }

    this.syncDisplay()
    this.drawerTarget.classList.remove("hidden")
    this.drawerTarget.setAttribute("aria-hidden", "false")
  }

  close(event) {
    if (event) event.preventDefault()
    this.drawerTarget.classList.add("hidden")
    this.drawerTarget.setAttribute("aria-hidden", "true")
    this.activeInput = null
  }

  backdropClose(event) {
    if (event.target === this.drawerTarget) {
      this.close()
    }
  }

  press(event) {
    event.preventDefault()
    if (!this.activeInput) return

    const key = event.currentTarget.dataset.key
    let value = this.activeInput.value || ""

    if (key === ".") {
      if (!this.decimalEnabled || value.includes(".")) return
      value = value === "" ? "0." : `${value}.`
    } else {
      if (this.maxLength && value.length >= this.maxLength) return
      value = `${value}${key}`
    }

    this.updateInput(value)
  }

  backspace(event) {
    event.preventDefault()
    if (!this.activeInput) return
    const value = (this.activeInput.value || "").slice(0, -1)
    this.updateInput(value)
  }

  clear(event) {
    event.preventDefault()
    if (!this.activeInput) return
    this.updateInput("")
  }

  updateInput(value) {
    this.activeInput.value = value
    this.activeInput.dispatchEvent(new Event("input", { bubbles: true }))
    this.syncDisplay()
  }

  syncDisplay() {
    if (!this.hasDisplayTarget || !this.activeInput) return
    const raw = this.activeInput.value || ""
    if (this.masked) {
      this.displayTarget.textContent = raw.length > 0 ? "•".repeat(raw.length) : "—"
    } else {
      this.displayTarget.textContent = raw.length > 0 ? raw : "0"
    }
  }
}
