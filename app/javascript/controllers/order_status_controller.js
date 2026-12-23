import { Controller } from "@hotwired/stimulus"

// Listens for live Solid Cable Turbo Stream order status updates (< 100ms)
// with a low-frequency fallback poll on GET /orders/:id/status.
export default class extends Controller {
  static targets = ["signal"]
  static values = {
    url: String,
    redirectUrl: String,
    initialStatus: String,
    interval: { type: Number, default: 15000 }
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

  signalTargetConnected(element) {
    const liveStatus = element.dataset.status
    if (liveStatus && liveStatus !== this.initialStatusValue && liveStatus !== "cancelled") {
      this.navigateTo(this.redirectUrlValue || this.urlValue)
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
        this.navigateTo(data.redirect_url)
      }
    } catch (_) {
      // Silently retry on transient network hiccup
    }
  }

  navigateTo(targetUrl) {
    this.disconnect()
    if (window.Turbo) {
      window.Turbo.visit(targetUrl)
    } else {
      window.location.href = targetUrl
    }
  }
}
