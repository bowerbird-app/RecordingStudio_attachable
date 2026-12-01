import { Controller } from "@hotwired/stimulus"
import { DirectUpload } from "@rails/activestorage"
import { preprocessImageFile } from "controllers/recording_studio_attachable/image_preprocessing"
import { dimensionErrorForFile } from "controllers/recording_studio_attachable/image_limits"

export default class extends Controller {
  static targets = ["signedBlobInput", "submitButton", "status"]

  static values = {
    i18n: Object,
    directUploadUrl: String,
    maxFileSize: Number,
    imageProcessingEnabled: Boolean,
    imageProcessingMaxWidth: Number,
    imageProcessingMaxHeight: Number,
    imageProcessingQuality: Number,
    maxImagePixels: Number,
    maxImageLongestSide: Number,
    imageTooLargeMessage: String,
    autoSubmit: { type: Boolean, default: false },
    signedBlobFieldName: { type: String, default: "attachment[signed_blob_id]" }
  }

  i18nText(key, fallback) {
    const bag = this.hasI18nValue ? this.i18nValue : null
    const value = bag && typeof bag === "object" ? bag[key] : null
    return (typeof value === "string" && value.length) ? value : fallback
  }

  i18nFormat(key, fallback, replacements = {}) {
    let text = this.i18nText(key, fallback)
    Object.entries(replacements).forEach(([name, value]) => {
      text = text.replaceAll(`%{${name}}`, String(value))
    })
    return text
  }

  connect() {
    this.uploadInFlight = false
    this.pendingSubmit = false
  }

  async fileSelected(event) {
    const [file] = event.detail?.files || []
    this.releaseSourceFile(event)
    this.signedBlobInputTarget.value = ""
    if (!file) {
      this.showStatus("")
      return
    }

    this.uploadInFlight = true
    this.pendingSubmit = false
    this.toggleSubmitButton(true)

    try {
      const dimensionError = await dimensionErrorForFile(file, this.imageLimitOptions())
      if (dimensionError) {
        this.pendingSubmit = false
        this.showStatus(dimensionError, "error")
        return
      }

      const processed = await preprocessImageFile(file, this.imageProcessingOptions())
      const uploadFile = processed.file
      this.showStatus(processed.transformed
        ? this.i18nFormat("js.optimizing_complete_uploading", "Optimizing complete. Uploading %{name}…", { name: uploadFile.name })
        : this.i18nFormat("revision.uploading_name", "Uploading %{name}…", { name: uploadFile.name }))

      const blob = await this.directUpload(uploadFile)
      this.signedBlobInputTarget.name = this.signedBlobFieldNameValue
      this.signedBlobInputTarget.value = blob.signed_id
      this.showStatus(this.i18nFormat("revision.name_is_ready", "%{name} is ready.", { name: uploadFile.name }))

      if (this.autoSubmitValue) {
        this.element.requestSubmit()
      }
    } catch (error) {
      this.signedBlobInputTarget.value = ""
      this.showStatus(error?.message || this.i18nText("js.upload_failed", "Upload failed"))
    } finally {
      this.uploadInFlight = false
      this.toggleSubmitButton(false)
      if (this.pendingSubmit) {
        this.pendingSubmit = false
        this.element.requestSubmit()
      }
    }
  }

  handleSubmit(event) {
    if (!this.uploadInFlight) return

    event.preventDefault()
    this.pendingSubmit = true
    this.showStatus(this.i18nText("revision.waiting", "Waiting for the replacement upload to finish…"))
  }

  releaseSourceFile(event) {
    const input = event?.target?.querySelector?.("input[type='file']")
    if (!input) return

    input.value = ""
  }

  directUpload(file) {
    return new Promise((resolve, reject) => {
      const upload = new DirectUpload(file, this.directUploadUrlValue)
      upload.create((error, blob) => {
        if (error) {
          reject(error)
          return
        }

        resolve(blob)
      })
    })
  }

  imageLimitOptions() {
    return {
      maxPixels: this.maxImagePixelsValue,
      maxLongestSide: this.maxImageLongestSideValue,
      message: this.imageTooLargeMessageValue
    }
  }

  imageProcessingOptions() {
    return {
      enabled: this.imageProcessingEnabledValue,
      maxWidth: this.imageProcessingMaxWidthValue,
      maxHeight: this.imageProcessingMaxHeightValue,
      maxBytes: this.maxFileSizeValue,
      quality: this.imageProcessingQualityValue
    }
  }

  toggleSubmitButton(disabled) {
    if (!this.hasSubmitButtonTarget) return

    this.submitButtonTarget.disabled = disabled
  }

  showStatus(message, tone = "muted") {
    if (!this.hasStatusTarget) return

    this.statusTarget.textContent = message
    this.statusTarget.classList.toggle("hidden", !message)
    this.statusTarget.classList.toggle("text-red-600", tone === "error")
    this.statusTarget.classList.toggle("text-(--surface-muted-content-color)", tone !== "error")
  }
}
