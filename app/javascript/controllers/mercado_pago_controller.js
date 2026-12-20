import { Controller } from "@hotwired/stimulus"

// Manages Mercado Pago Card Payment Brick (real mode) and offline Mock Token presets (mock mode).
export default class extends Controller {
  static targets = ["brickContainer", "amountInput", "descriptionInput", "status", "mockToken", "mockPreset"]
  static values = {
    publicKey: String,
    locale: { type: String, default: "es-AR" },
    mockMode: { type: Boolean, default: false },
    submitUrl: { type: String, default: "/orders" }
  }

  connect() {
    if (this.mockModeValue) return
    if (!this.publicKeyValue) return

    this.brickController = null
    this.mountBrick()
  }

  disconnect() {
    this.unmountBrick()
  }

  selectMockPreset(event) {
    event.preventDefault()
    const token = event.currentTarget.dataset.token
    if (this.hasMockTokenTarget && token) {
      this.mockTokenTarget.value = token
    }
    this.mockPresetTargets.forEach((btn) => {
      const active = btn.dataset.token === token
      btn.classList.toggle("ring-2", active)
      btn.classList.toggle("ring-blue-600", active)
      btn.classList.toggle("bg-blue-50", active)
    })
  }

  async updateAmount() {
    if (this.mockModeValue || !this.brickController) return
    const amount = parseFloat(this.amountInputTarget.value || "0")
    if (amount > 0) {
      try {
        await this.brickController.update({ amount })
      } catch (_) {
        // Re-mount if update is unsupported by current Brick state
        await this.mountBrick()
      }
    }
  }

  async mountBrick() {
    if (!this.hasBrickContainerTarget) return
    this.setStatus("Cargando formulario seguro de Mercado Pago...")

    try {
      await this.loadSdk()
      await this.unmountBrick()

      const mp = new window.MercadoPago(this.publicKeyValue, { locale: this.localeValue })
      const bricksBuilder = mp.bricks()
      const amount = Math.max(parseFloat(this.amountInputTarget?.value || "1") || 1, 1)

      this.brickController = await bricksBuilder.create("cardPayment", this.brickContainerTarget.id, {
        initialization: { amount },
        customization: {
          visual: { style: { theme: "flat" } }
        },
        callbacks: {
          onReady: () => this.setStatus(""),
          onError: (err) => {
            this.setStatus(`Error de Mercado Pago: ${err?.message || "verifique las credenciales"}`)
          },
          onSubmit: (cardFormData) => this.submitCardForm(cardFormData)
        }
      })
    } catch (error) {
      this.setStatus(`No se pudo cargar MercadoPago.js: ${error.message}`)
    }
  }

  async unmountBrick() {
    if (this.brickController) {
      try {
        await this.brickController.unmount()
      } catch (_) {}
      this.brickController = null
    }
  }

  async submitCardForm(cardFormData) {
    const csrfToken = document.querySelector("meta[name='csrf-token']")?.content
    const amount = parseFloat(this.amountInputTarget?.value || cardFormData.transaction_amount || "0")

    const response = await fetch(this.submitUrlValue, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "Accept": "application/json",
        "X-CSRF-Token": csrfToken
      },
      body: JSON.stringify({
        order: {
          payment_provider: "mercado_pago",
          amount: amount,
          description: this.descriptionInputTarget?.value || "",
          card_token: cardFormData.token,
          payment_method_id: cardFormData.payment_method_id,
          issuer_id: cardFormData.issuer_id,
          finana: cardFormData.installments,
          payer_email: cardFormData.payer?.email,
          payer_identification_type: cardFormData.payer?.identification?.type,
          payer_identification_number: cardFormData.payer?.identification?.number
        }
      })
    })

    const data = await response.json()
    if (!response.ok) {
      this.setStatus((data.errors || ["No se pudo procesar el pago."]).join(", "))
      throw new Error("Payment rejected")
    }

    if (data.redirect_url) {
      if (window.Turbo) {
        window.Turbo.visit(data.redirect_url)
      } else {
        window.location.href = data.redirect_url
      }
    }
  }

  setStatus(message) {
    if (!this.hasStatusTarget) return
    this.statusTarget.textContent = message
    this.statusTarget.classList.toggle("hidden", !message)
  }

  loadSdk() {
    if (window.MercadoPago) return Promise.resolve()

    return new Promise((resolve, reject) => {
      const existing = document.querySelector("script[data-mp-sdk='true']")
      if (existing) {
        existing.addEventListener("load", resolve)
        existing.addEventListener("error", () => reject(new Error("SDK load failed")))
        return
      }
      const script = document.createElement("script")
      script.src = "https://sdk.mercadopago.com/js/v2"
      script.async = true
      script.dataset.mpSdk = "true"
      script.onload = resolve
      script.onerror = () => reject(new Error("No se pudo conectar con sdk.mercadopago.com"))
      document.head.appendChild(script)
    })
  }
}
