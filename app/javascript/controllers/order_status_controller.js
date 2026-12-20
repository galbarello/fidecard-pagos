import { Controller } from "@hotwired/stimulus"

// Polls GET /orders/:id/status while waiting for a QR scan or pending payment.
// Automatically navigates via Turbo when the order transitions to a new/terminal state.
export default class extends Controller {
  static values = {
    url: String,
    initialStatus: String,
    interval: { type: Number, default: 3000 }
  }

  connect() {
    if (!this.urlValue) return
    this.timer = setInterval(() => this.check(), this.intervalValue)
  }

  disconnect() {
    if (this.timer) {
      clearInterval(this.timer)
      this.timer = null
    }
  }

  async check(event) {
    if (event) event.preventDefault()
    try {
      const response = await fetch(this.urlValue, {
        headers: { "Accept": "application/json" }
      })
      if (!response.ok) return

      const data = await response.json()
      if (data.status !== this.initialStatusValue || data.terminal) {
        this.disconnect()
        if (window.Turbo) {
          window.Turbo.visit(data.redirect_url)
        } else {
          window.location.href = data.redirect_url
        }
      }
    } catch (_) {
      // Silently retry on transient network hiccup
    }
  }
}
