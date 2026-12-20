import { Controller } from "@hotwired/stimulus"

// Live rear-camera EAN-13 / EAN-8 / UPC / Code-128 barcode scanner.
// Uses native BarcodeDetector on Android Chrome / Edge and automatically falls back
// to @zxing/browser on iOS Safari, with a manual EAN input fallback inside the modal.
export default class extends Controller {
  static targets = ["modal", "video", "status", "manualInput"]
  static values = {
    mode: { type: String, default: "fill" }, // "fill" | "lookup"
    inputSelector: { type: String, default: "#product_ean" },
    lookupUrl: { type: String, default: "/products/lookup" },
    newProductUrl: { type: String, default: "/products/new" }
  }

  connect() {
    this.stream = null
    this.scanning = false
    this.rafId = null
    this.zxingControls = null
  }

  disconnect() {
    this.stopCamera()
  }

  async open(event) {
    if (event) event.preventDefault()
    if (!this.hasModalTarget) return

    this.modalTarget.classList.remove("hidden")
    this.modalTarget.setAttribute("aria-hidden", "false")
    this.setStatus("Iniciando cámara trasera...")
    await this.startCamera()
  }

  close(event) {
    if (event) event.preventDefault()
    this.stopCamera()
    if (this.hasModalTarget) {
      this.modalTarget.classList.add("hidden")
      this.modalTarget.setAttribute("aria-hidden", "true")
    }
  }

  backdropClose(event) {
    if (event.target === this.modalTarget) {
      this.close()
    }
  }

  submitManual(event) {
    event.preventDefault()
    const code = this.hasManualInputTarget ? this.manualInputTarget.value.trim() : ""
    if (!code) return
    this.handleDetectedCode(code)
  }

  async startCamera() {
    if (!navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) {
      this.setStatus("Cámara no disponible en este navegador. Ingresá el código EAN manualmente.")
      return
    }

    try {
      this.stream = await navigator.mediaDevices.getUserMedia({
        video: {
          facingMode: { ideal: "environment" },
          width: { ideal: 1280 },
          height: { ideal: 720 }
        },
        audio: false
      })

      this.videoTarget.srcObject = this.stream
      await this.videoTarget.play()
      this.scanning = true

      if ("BarcodeDetector" in window) {
        this.setStatus("Apuntá al código de barras (EAN-13 / EAN-8 / UPC)...")
        this.startNativeDetector()
      } else {
        this.setStatus("Cargando lector compatible con iOS Safari...")
        await this.startZxingFallback()
      }
    } catch (error) {
      this.setStatus("No se pudo acceder a la cámara. Permití el acceso o ingresá el EAN abajo.")
    }
  }

  startNativeDetector() {
    const detector = new window.BarcodeDetector({
      formats: ["ean_13", "ean_8", "upc_a", "upc_e", "code_128", "code_39"]
    })

    const tick = async () => {
      if (!this.scanning) return
      try {
        if (this.videoTarget.readyState >= 2) {
          const barcodes = await detector.detect(this.videoTarget)
          if (barcodes.length > 0 && barcodes[0].rawValue) {
            this.handleDetectedCode(barcodes[0].rawValue)
            return
          }
        }
      } catch (_) {
        // Ignore single-frame detection errors
      }
      this.rafId = requestAnimationFrame(tick)
    }
    this.rafId = requestAnimationFrame(tick)
  }

  async startZxingFallback() {
    try {
      const { BrowserMultiFormatReader } = await import(
        "https://cdn.jsdelivr.net/npm/@zxing/browser@0.1.5/+esm"
      )
      if (!this.scanning) return

      this.setStatus("Apuntá al código de barras (modo compatible iOS)...")
      const reader = new BrowserMultiFormatReader()
      this.zxingControls = await reader.decodeFromVideoElement(
        this.videoTarget,
        (result) => {
          if (result && result.getText && this.scanning) {
            this.handleDetectedCode(result.getText())
          }
        }
      )
    } catch (_) {
      this.setStatus("No se pudo iniciar el lector automático. Ingresá el EAN manualmente.")
    }
  }

  async handleDetectedCode(rawCode) {
    const code = String(rawCode).trim()
    if (!code) return

    if (navigator.vibrate) {
      navigator.vibrate(50)
    }

    this.close()

    if (this.modeValue === "lookup") {
      await this.lookupAndNavigate(code)
    } else if (this.modeValue === "event") {
      this.element.dispatchEvent(new CustomEvent("barcode:scanned", { detail: { ean: code }, bubbles: true }))
    } else {
      const target = document.querySelector(this.inputSelectorValue)
      if (target) {
        target.value = code
        target.dispatchEvent(new Event("input", { bubbles: true }))
        target.dispatchEvent(new CustomEvent("barcode:scanned", { detail: { ean: code }, bubbles: true }))
      }
    }
  }

  async lookupAndNavigate(ean) {
    try {
      const response = await fetch(`${this.lookupUrlValue}?ean=${encodeURIComponent(ean)}`, {
        headers: { Accept: "application/json" }
      })
      if (response.ok) {
        const product = await response.json()
        this.visit(product.url)
      } else {
        this.visit(`${this.newProductUrlValue}?ean=${encodeURIComponent(ean)}`)
      }
    } catch (_) {
      this.visit(`${this.newProductUrlValue}?ean=${encodeURIComponent(ean)}`)
    }
  }

  visit(url) {
    if (window.Turbo) {
      window.Turbo.visit(url)
    } else {
      window.location.href = url
    }
  }

  stopCamera() {
    this.scanning = false
    if (this.rafId) {
      cancelAnimationFrame(this.rafId)
      this.rafId = null
    }
    if (this.zxingControls && typeof this.zxingControls.stop === "function") {
      try {
        this.zxingControls.stop()
      } catch (_) {}
      this.zxingControls = null
    }
    if (this.stream) {
      this.stream.getTracks().forEach((track) => track.stop())
      this.stream = null
    }
    if (this.hasVideoTarget) {
      this.videoTarget.srcObject = null
    }
  }

  setStatus(message) {
    if (!this.hasStatusTarget) return
    this.statusTarget.textContent = message
  }
}
