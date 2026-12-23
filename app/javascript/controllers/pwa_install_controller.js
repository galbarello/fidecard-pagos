import { Controller } from "@hotwired/stimulus"

// Guides mobile shoppers and merchants to install Fidecard Pagos or their
// digital loyalty card to the home screen (Android 1-tap prompt + iOS Safari steps).
export default class extends Controller {
  static targets = ["container", "installButton", "iosSteps", "fallback", "installedBadge"]

  connect() {
    this.deferredPrompt = null
    this.onBeforeInstallPrompt = this.handleBeforeInstallPrompt.bind(this)
    this.onAppInstalled = this.handleAppInstalled.bind(this)

    if (this.isStandalone()) {
      this.showInstalled()
      return
    }

    window.addEventListener("beforeinstallprompt", this.onBeforeInstallPrompt)
    window.addEventListener("appinstalled", this.onAppInstalled)

    if (this.isIos()) {
      this.showIosSteps()
    } else {
      this.showFallback()
    }
  }

  disconnect() {
    window.removeEventListener("beforeinstallprompt", this.onBeforeInstallPrompt)
    window.removeEventListener("appinstalled", this.onAppInstalled)
  }

  async install() {
    if (!this.deferredPrompt) return

    this.deferredPrompt.prompt()
    const choice = await this.deferredPrompt.userChoice
    this.deferredPrompt = null

    if (choice && choice.outcome === "accepted") {
      this.showInstalled()
    }
  }

  handleBeforeInstallPrompt(event) {
    event.preventDefault()
    this.deferredPrompt = event
    if (this.hasInstallButtonTarget) {
      this.installButtonTarget.classList.remove("hidden")
    }
    if (this.hasFallbackTarget) {
      this.fallbackTarget.classList.add("hidden")
    }
  }

  handleAppInstalled() {
    this.deferredPrompt = null
    this.showInstalled()
  }

  showIosSteps() {
    if (this.hasIosStepsTarget) this.iosStepsTarget.classList.remove("hidden")
    if (this.hasFallbackTarget) this.fallbackTarget.classList.add("hidden")
  }

  showFallback() {
    if (this.hasFallbackTarget) this.fallbackTarget.classList.remove("hidden")
  }

  showInstalled() {
    if (this.hasInstallButtonTarget) this.installButtonTarget.classList.add("hidden")
    if (this.hasIosStepsTarget) this.iosStepsTarget.classList.add("hidden")
    if (this.hasFallbackTarget) this.fallbackTarget.classList.add("hidden")
    if (this.hasInstalledBadgeTarget) {
      this.installedBadgeTarget.classList.remove("hidden")
    } else if (this.hasContainerTarget) {
      this.containerTarget.classList.add("hidden")
    }
  }

  isStandalone() {
    return window.matchMedia("(display-mode: standalone)").matches || window.navigator.standalone === true
  }

  isIos() {
    const ua = window.navigator.userAgent || ""
    return /iPad|iPhone|iPod/.test(ua) || (navigator.platform === "MacIntel" && navigator.maxTouchPoints > 1)
  }
}
