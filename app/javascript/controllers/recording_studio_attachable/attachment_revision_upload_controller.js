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
    signedBlobFieldName: { type: String, default: "attachment[signed_blob_id]" },
    multiple: { type: Boolean, default: false },
    maxFileCount: Number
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
    const selected = Array.from(event.detail?.files || []).filter(Boolean)
    this.releaseSourceFile(event)
    this.resetSignedBlobFields()
    if (selected.length === 0) {
      this.showStatus("")
      return
    }

    const files = this.multipleValue ? selected : selected.slice(0, 1)
    if (this.exceedsFileCount(files)) {
      this.showStatus(this.maxFilesMessage(), "error")
      return
    }

    await this.uploadFiles(files)
  }

  async uploadFiles(files) {
    this.uploadInFlight = true
    this.pendingSubmit = false
    this.uploadFailed = false
    this.toggleSubmitButton(true)

    try {
      const prepared = []
      for (let index = 0; index < files.length; index += 1) {
        const file = files[index]
        if (files.length > 1) this.showStatus(this.uploadingCount(index, files.length))

        const dimensionError = await dimensionErrorForFile(file, this.imageLimitOptions())
        if (dimensionError) {
          this.failUpload(dimensionError, "error")
          return
        }

        const processed = await preprocessImageFile(file, this.imageProcessingOptions())
        if (files.length === 1) this.showSingleFileProgress(processed)
        prepared.push(processed)
      }

      const signedIds = []
      for (let index = 0; index < prepared.length; index += 1) {
        const uploadFile = prepared[index].file
        if (prepared.length > 1) this.showStatus(this.uploadingCount(index, prepared.length))
        const blob = await this.directUpload(uploadFile)
        signedIds.push(blob.signed_id)
      }

      this.assignSignedBlobIds(signedIds)
      if (prepared.length === 1) {
        this.showStatus(this.i18nFormat("revision.name_is_ready", "%{name} is ready.", { name: prepared[0].file.name }))
      }

      if (this.autoSubmitValue) {
        this.element.requestSubmit()
      }
    } catch (error) {
      this.failUpload(error?.message || this.i18nText("js.upload_failed", "Upload failed"))
    } finally {
      this.uploadInFlight = false
      this.toggleSubmitButton(false)
      const submitPending = this.pendingSubmit && !this.uploadFailed
      this.pendingSubmit = false
      if (submitPending) this.element.requestSubmit()
    }
  }

  exceedsFileCount(files) {
    if (!this.multipleValue || !this.hasMaxFileCountValue) return false

    const limit = this.maxFileCountValue
    return limit > 0 && files.length > limit
  }

  maxFilesMessage() {
    const noun = this.maxFileCountValue === 1
      ? this.i18nText("js.file_noun.one", "file")
      : this.i18nText("js.file_noun.other", "files")
    return this.i18nFormat(
      "js.max_files_up_to",
      "You can upload up to %{count} %{noun} at a time",
      { count: this.maxFileCountValue, noun }
    )
  }

  uploadingCount(index, total) {
    return this.i18nFormat("revision.uploading_count", "Uploading %{index} of %{total}", {
      index: index + 1,
      total
    })
  }

  showSingleFileProgress(processed) {
    const uploadFile = processed.file
    this.showStatus(processed.transformed
      ? this.i18nFormat("js.optimizing_complete_uploading", "Optimizing complete. Uploading %{name}…", { name: uploadFile.name })
      : this.i18nFormat("revision.uploading_name", "Uploading %{name}…", { name: uploadFile.name }))
  }

  failUpload(message, tone) {
    this.uploadFailed = true
    this.resetSignedBlobFields()
    this.showStatus(message, tone)
  }

  resetSignedBlobFields() {
    this.element.querySelectorAll("[data-extra-signed-blob]").forEach((field) => field.remove())
    if (this.hasSignedBlobInputTarget) this.signedBlobInputTarget.value = ""
  }

  assignSignedBlobIds(signedIds) {
    const field = this.signedBlobInputTarget
    field.name = this.signedBlobFieldNameValue
    field.value = signedIds[0] || ""
    let anchor = field
    signedIds.slice(1).forEach((signedId) => {
      const extra = field.cloneNode()
      extra.removeAttribute("data-recording-studio-attachable--attachment-revision-upload-target")
      extra.dataset.extraSignedBlob = "true"
      extra.value = signedId
      anchor.insertAdjacentElement("afterend", extra)
      anchor = extra
    })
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
