import { Controller } from "@hotwired/stimulus"

// Rear-camera photo capture with instant preview and client-side canvas compression
// so phone photos upload quickly over mobile networks into Active Storage.
export default class extends Controller {
  static targets = ["input", "preview", "placeholder", "status"]
  static values = {
    maxDimension: { type: Number, default: 1024 },
    quality: { type: Number, default: 0.82 }
  }

  async preview() {
    const file = this.inputTarget.files?.[0]
    if (!file || !file.type.startsWith("image/")) return

    this.showPreview(URL.createObjectURL(file))

    // Compress large camera photos (> 350 KB) client-side before form submission
    if (file.size > 350 * 1024 && typeof DataTransfer !== "undefined") {
      try {
        this.setStatus("Optimizando foto para carga rápida...")
        const compressed = await this.compressImage(file)
        if (compressed && compressed.size < file.size) {
          const transfer = new DataTransfer()
          transfer.items.add(compressed)
          this.inputTarget.files = transfer.files
          const kb = Math.max(1, Math.round(compressed.size / 1024))
          this.setStatus(`Foto lista (${kb} KB)`)
          return
        }
      } catch (_) {
        // Keep original file if canvas compression is unavailable
      }
    }

    const kb = Math.max(1, Math.round(file.size / 1024))
    this.setStatus(`Foto lista (${kb} KB)`)
  }

  showPreview(src) {
    if (this.hasPreviewTarget) {
      this.previewTarget.src = src
      this.previewTarget.classList.remove("hidden")
    }
    if (this.hasPlaceholderTarget) {
      this.placeholderTarget.classList.add("hidden")
    }
  }

  setStatus(message) {
    if (!this.hasStatusTarget) return
    this.statusTarget.textContent = message
    this.statusTarget.classList.toggle("hidden", !message)
  }

  compressImage(file) {
    return new Promise((resolve, reject) => {
      const img = new Image()
      const url = URL.createObjectURL(file)
      img.onload = () => {
        URL.revokeObjectURL(url)
        let { width, height } = img
        const max = this.maxDimensionValue
        if (width > max || height > max) {
          if (width >= height) {
            height = Math.round((height * max) / width)
            width = max
          } else {
            width = Math.round((width * max) / height)
            height = max
          }
        }
        const canvas = document.createElement("canvas")
        canvas.width = width
        canvas.height = height
        const ctx = canvas.getContext("2d")
        if (!ctx) return resolve(null)
        ctx.drawImage(img, 0, 0, width, height)
        canvas.toBlob(
          (blob) => {
            if (!blob) return resolve(null)
            const name = file.name.replace(/\.[^.]+$/, "") + ".jpg"
            resolve(new File([blob], name, { type: "image/jpeg", lastModified: Date.now() }))
          },
          "image/jpeg",
          this.qualityValue
        )
      }
      img.onerror = (err) => {
        URL.revokeObjectURL(url)
        reject(err)
      }
      img.src = url
    })
  }
}
