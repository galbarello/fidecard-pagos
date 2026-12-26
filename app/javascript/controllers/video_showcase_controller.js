import { Controller } from "@hotwired/stimulus"

// Switches between pre-recorded mobile product walkthrough clips inside the /hola iPhone frame.
export default class extends Controller {
  static targets = ["tab", "panel", "video"]
  static values = { active: { type: String, default: "caja" } }

  connect() {
    this.render()
  }

  select(event) {
    const key = event.currentTarget.dataset.key
    if (!key) return
    this.activeValue = key
    this.render()
  }

  render() {
    const activeKey = this.activeValue

    this.tabTargets.forEach((tab) => {
      const isActive = tab.dataset.key === activeKey
      tab.setAttribute("aria-selected", isActive ? "true" : "false")
      tab.classList.toggle("bg-brand-600", isActive)
      tab.classList.toggle("text-white", isActive)
      tab.classList.toggle("shadow-sm", isActive)
      tab.classList.toggle("bg-white", !isActive)
      tab.classList.toggle("text-ink-800", !isActive)
      tab.classList.toggle("border", !isActive)
      tab.classList.toggle("border-border", !isActive)
    })

    this.panelTargets.forEach((panel) => {
      const isActive = panel.dataset.key === activeKey
      panel.classList.toggle("hidden", !isActive)
    })

    this.videoTargets.forEach((video) => {
      if (video.dataset.key === activeKey) {
        video.currentTime = 0
        const promise = video.play()
        if (promise && typeof promise.catch === "function") promise.catch(() => {})
      } else {
        video.pause()
      }
    })
  }
}
