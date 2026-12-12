import { Controller } from "@hotwired/stimulus"

// Displays live installment count (1-36 cuotas) and handles quick-select buttons.
export default class extends Controller {
  static targets = ["input", "output", "chip"]

  connect() {
    this.update()
  }

  update() {
    const val = parseInt(this.inputTarget.value || "1", 10)
    const label = val === 1 ? "1 cuota" : `${val} cuotas`
    this.outputTarget.textContent = label

    this.chipTargets.forEach((chip) => {
      const selected = parseInt(chip.dataset.value, 10) === val
      chip.classList.toggle("bg-blue-600", selected)
      chip.classList.toggle("text-white", selected)
      chip.classList.toggle("border-blue-600", selected)
      chip.classList.toggle("bg-white", !selected)
      chip.classList.toggle("text-slate-700", !selected)
      chip.classList.toggle("border-slate-300", !selected)
    })
  }

  select(event) {
    event.preventDefault()
    this.inputTarget.value = event.currentTarget.dataset.value
    this.update()
  }
}
