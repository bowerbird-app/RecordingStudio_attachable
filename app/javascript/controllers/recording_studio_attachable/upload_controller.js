import { Controller } from "@hotwired/stimulus"
import { DirectUpload } from "@rails/activestorage"
import { getUploadProviderLauncher, onUploadProviderLaunchersChanged, relaunchUploadProvider } from "controllers/recording_studio_attachable/provider_launchers"
import { preprocessImageFile, shouldPreprocessImageFile } from "controllers/recording_studio_attachable/image_preprocessing"
import { dimensionErrorForFile } from "controllers/recording_studio_attachable/image_limits"

const PROVIDER_EVENT_STORAGE_KEY = "recording-studio-attachable:provider-event"
const PROVIDER_EVENT_CHANNEL_NAME = `${PROVIDER_EVENT_STORAGE_KEY}:channel`

async function readProviderBootstrapPayload(response) {
  try {
    return await response.json()
  } catch (_error) {
    return {}
  }
}

function providerBootstrapError(payload, response, fallback) {
  const error = new Error(payload.error || response.statusText || fallback || "Could not load provider bootstrap data.")
  error.status = response.status
  return error
}

export default class extends Controller {
  static targets = ["queue", "progressTemplate"]
  static values = {
    i18n: Object,
    directUploadUrl: String,
    finalizeUrl: String,
    maxFileSize: Number,
    maxFilesCount: Number,
    imageProcessingEnabled: Boolean,
    imageProcessingMaxWidth: Number,
    imageProcessingMaxHeight: Number,
    imageProcessingQuality: Number,
    maxImagePixels: Number,
    maxImageLongestSide: Number,
    imageTooLargeMessage: String,
    removeButtonTemplate: String,
    allowedContentTypes: String,
    successBehavior: { type: String, default: "redirect" },
    csrfToken: String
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
    this.files = []
    this.finalizeRequestInFlight = false
    this.providerButtonsByKey = new Map()
    this.remoteStageTimers = new Map()
    this.handleProviderMessage = this.handleProviderMessage.bind(this)
    this.handleProviderStorage = this.handleProviderStorage.bind(this)
    this.handleProviderChannelMessage = this.handleProviderChannelMessage.bind(this)
    window.addEventListener("message", this.handleProviderMessage)
    window.addEventListener("storage", this.handleProviderStorage)

    if (window.BroadcastChannel) {
      this.providerEventChannel = new window.BroadcastChannel(PROVIDER_EVENT_CHANNEL_NAME)
      this.providerEventChannel.addEventListener("message", this.handleProviderChannelMessage)
    }

    this.pickerPrefetchAbort = new AbortController()
    this.stopLauncherWatch = onUploadProviderLaunchersChanged(() => this.prefetchClientPickers())
    this.prefetchClientPickers()
  }

  disconnect() {
    this.files.forEach((entry) => this.revokePreview(entry))
    this.clearAllRemoteStageTimers()
    this.clientPickerButtons().forEach((button) => {
      delete button.dataset.providerPrefetchBound
    })
    this.pickerPrefetchAbort?.abort()
    this.stopLauncherWatch?.()
    window.removeEventListener("message", this.handleProviderMessage)
    window.removeEventListener("storage", this.handleProviderStorage)

    if (this.providerEventChannel) {
      this.providerEventChannel.removeEventListener("message", this.handleProviderChannelMessage)
      this.providerEventChannel.close()
      this.providerEventChannel = null
    }
  }

  async launchProvider(event) {
    const button = event.currentTarget
    const { providerKey, providerStrategy } = button.dataset
    if (providerKey) this.providerButtonsByKey.set(providerKey, button)

    if (providerStrategy === "modal_page") {
      this.openProviderModal(button)
      return
    }

    if (providerStrategy === "client_picker") {
      await this.launchClientPicker(button, { gesture: true })
    }
  }

  openProviderModal(button) {
    const frameUrl = button.dataset.providerFrameUrl
    const modalId = button.dataset.providerModalId || button.dataset.modalId
    if (!frameUrl || !modalId) return

    const frame = this.findProviderFrame(modalId)
    if (!frame) return

    if (!frame.dataset.sourceUrl) {
      frame.dataset.sourceUrl = frameUrl
    }

    if (frame.getAttribute("src") !== frameUrl) {
      frame.setAttribute("src", frameUrl)
    }
  }

  async launchClientPicker(button, { gesture = false } = {}) {
    const launcherName = button.dataset.providerLauncher
    const launcher = getUploadProviderLauncher(launcherName)
    if (!launcher) {
      this.setProviderStatus(this.i18nText("js.provider_unavailable", "This upload provider is not available on this page."), "error")
      return
    }

    this.clearProviderStatus()

    try {
      await launcher.launch({
        button,
        controller: this,
        providerKey: button.dataset.providerKey,
        bootstrapUrl: button.dataset.providerBootstrapUrl,
        importUrl: button.dataset.providerImportUrl,
        gesture
      })
    } catch (error) {
      this.setProviderStatus(error?.message || this.i18nText("js.could_not_open_picker", "Could not open the provider picker."), "error")
    }
  }

  clientPickerButtons() {
    return Array.from(this.element.querySelectorAll("[data-provider-strategy='client_picker']"))
  }

  prefetchClientPickers() {
    this.clientPickerButtons().forEach((button) => this.bindClientPickerPrefetch(button))
  }

  bindClientPickerPrefetch(button) {
    const run = () => this.prefetchClientPicker(button)
    run()
    if (button.dataset.providerPrefetchBound === "true") return

    button.dataset.providerPrefetchBound = "true"
    const signal = this.pickerPrefetchAbort?.signal
    button.addEventListener("pointerenter", run, { signal })
    button.addEventListener("focus", run, { signal })
  }

  prefetchClientPicker(button) {
    if (button.disabled) return

    const launcher = getUploadProviderLauncher(button.dataset.providerLauncher)
    launcher?.prefetch?.({
      button,
      controller: this,
      providerKey: button.dataset.providerKey,
      bootstrapUrl: button.dataset.providerBootstrapUrl,
      importUrl: button.dataset.providerImportUrl
    })
  }

  filesSelected(event) {
    const incoming = Array.from(event.detail?.files || []).filter(Boolean)
    const known = new Set(this.files.map((entry) => entry.file).filter(Boolean))
    const fresh = incoming.filter((file) => !known.has(file))
    if (fresh.length > 0) {
      this.addFiles(fresh)
      return
    }

    const stillSelected = new Set(incoming)
    const removed = this.files.filter((entry) => entry.file && !stillSelected.has(entry.file))
    if (removed.length === 0) return

    removed.forEach((entry) => {
      this.clearRemoteStageTimer(entry.id)
      this.revokePreview(entry)
    })
    const removedIds = new Set(removed.map((entry) => entry.id))
    this.files = this.files.filter((entry) => !removedIds.has(entry.id))
    this.renderQueue()
  }

  finalize() {
    if (this.finalizeRequestInFlight || !this.queueSettled()) return

    const readyEntries = this.finalizableEntries()
    if (readyEntries.length === 0) return

    this.finalizeRequestInFlight = true
    readyEntries.forEach((entry) => {
      entry.status = entry.providerPayload ? "importing" : "finalizing"
      this.renderEntry(entry)
      if (entry.providerPayload) this.scheduleRemoteAttachStage(entry)
    })

    fetch(this.finalizeUrlValue, {
      method: "POST",
      credentials: "same-origin",
      headers: {
        "Content-Type": "application/json",
        "X-CSRF-Token": this.csrfToken(),
        "X-Requested-With": "XMLHttpRequest",
        Accept: "application/json"
      },
      body: JSON.stringify({
        attachment_import: {
          attachments: readyEntries.map((entry) => this.serializedEntry(entry))
        }
      })
    })
      .then(async (response) => {
        const payload = await response.json()
        if (!response.ok) throw payload

        readyEntries.forEach((entry) => {
          this.clearRemoteStageTimer(entry.id)
          entry.status = "attached"
          this.renderEntry(entry)
        })
        this.finishUpload({
          attachments: payload.attachments || [],
          redirectPath: payload.redirect_path || this.finalizeUrlValue
        })
      })
      .catch((error) => {
        const errorsByBlobId = new Map(
          Array.from(error?.errors || []).map((item) => [item.signed_blob_id, item.error])
        )

        readyEntries.forEach((entry) => {
          this.clearRemoteStageTimer(entry.id)
          entry.status = "failed"
          entry.error = errorsByBlobId.get(entry.signedBlobId) || error?.error || error?.message || this.i18nText("js.finalization_failed", "Finalization failed")
          this.renderEntry(entry)
        })
      })
      .finally(() => {
        this.finalizeRequestInFlight = false
        this.maybeFinalize()
      })
  }

  retry(event) {
    const id = event.currentTarget.dataset.id
    const entry = this.files.find((item) => item.id === id)
    if (!entry) return

    entry.error = null
    if (entry.providerPayload) {
      entry.status = "selected"
      this.renderEntry(entry)
      this.maybeFinalize()
    } else if (entry.signedBlobId) {
      entry.status = "uploaded"
      this.renderEntry(entry)
      this.maybeFinalize()
    } else {
      this.uploadEntry(entry)
    }
  }

  remove(event) {
    const id = event.currentTarget.dataset.id
    const entry = this.files.find((item) => item.id === id)
    this.files = this.files.filter((item) => item.id !== id)
    this.clearRemoteStageTimer(id)
    this.revokePreview(entry)
    this.renderQueue()
  }

  addFiles(files) {
    const availableSlots = this.hasMaxFilesCountValue
      ? Math.max(this.maxFilesCountValue - this.queueableEntryCount(), 0)
      : files.length

    files.forEach((file, index) => {
      const exceedsCount = this.hasMaxFilesCountValue && index >= availableSlots
      const entry = {
        id: crypto.randomUUID(),
        file,
        name: file.name.replace(/\.[^.]+$/, ""),
        description: "",
        previewUrl: file.type.startsWith("image/") ? URL.createObjectURL(file) : null,
        progress: 0,
        status: exceedsCount ? "invalid" : this.initialStatusFor(file),
        error: null,
        signedBlobId: null
      }
      if (exceedsCount) {
        entry.error = this.maxFilesError()
      } else if (entry.status === "invalid") {
        entry.error = this.validationError(file)
      }
      this.files.push(entry)
      this.renderQueue()
      if (entry.status === "pending") this.uploadEntry(entry)
    })
  }

  addProviderSelections(providerKey, selections) {
    const availableSlots = this.hasMaxFilesCountValue
      ? Math.max(this.maxFilesCountValue - this.queueableEntryCount(), 0)
      : selections.length

    selections.forEach((selection, index) => {
      const exceedsCount = this.hasMaxFilesCountValue && index >= availableSlots
      const entry = {
        id: crypto.randomUUID(),
        file: null,
        name: selection.name || selection.id || this.i18nText("js.remote_file", "Remote file"),
        description: selection.description || "",
        previewUrl: null,
        progress: 0,
        status: exceedsCount ? "invalid" : "selected",
        error: null,
        signedBlobId: null,
        providerKey,
        providerPayload: this.normalizedProviderPayload(selection),
        contentType: selection.mimeType || selection.mime_type || selection.type || "",
        byteSize: selection.byteSize || selection.size || null
      }

      if (exceedsCount) {
        entry.error = this.maxFilesError()
      }

      this.files.push(entry)
      this.renderQueue()
    })
  }

  async uploadEntry(entry) {
    try {
      entry.status = "processing"
      this.renderEntry(entry)

      const dimensionError = await dimensionErrorForFile(entry.file, this.imageLimitOptions())
      if (dimensionError) {
        entry.status = "invalid"
        entry.error = dimensionError
        this.renderEntry(entry)
        return
      }

      await this.preprocessEntryFile(entry)

      const validationError = this.validationError(entry.file)
      if (validationError) {
        entry.status = "invalid"
        entry.error = validationError
        this.renderEntry(entry)
        return
      }

      entry.status = "uploading"
      this.renderEntry(entry)

      const upload = new DirectUpload(entry.file, this.directUploadUrlValue, {
        directUploadWillStoreFileWithXHR: (request) => this.bindUploadProgress(request, entry)
      })

      upload.create((error, blob) => {
        if (error) {
          entry.status = "failed"
          entry.error = error?.message || String(error)
        } else {
          entry.status = "uploaded"
          entry.progress = 100
          entry.signedBlobId = blob.signed_id
        }
        this.renderEntry(entry)
        this.maybeFinalize()
      })
    } catch (error) {
      entry.status = "failed"
      entry.error = error?.message || this.i18nText("js.could_not_prepare_file", "Could not prepare file for upload")
      this.renderEntry(entry)
    }
  }

  bindUploadProgress(request, entry) {
    request.upload.addEventListener("progress", (event) => {
      if (!event.lengthComputable) return

      entry.progress = Math.round((event.loaded / event.total) * 100)
      this.renderEntry(entry)
    })
  }

  initialStatusFor(file) {
    return this.initialValidationError(file) ? "invalid" : "pending"
  }

  validationError(file) {
    if (this.maxFileSizeValue && file.size > this.maxFileSizeValue) return this.i18nText("js.file_exceeds_max_size", "File exceeds the maximum allowed size")
    if (!this.contentTypeAllowed(file)) {
      return this.i18nFormat("js.type_not_allowed", "%{type} is not allowed. Allowed types: %{types}", { type: file.type || this.i18nText("js.unknown_type", "Unknown type"), types: this.allowedContentTypePatterns().join(", ") })
    }

    return null
  }

  initialValidationError(file) {
    if (this.deferSizeValidationUntilAfterProcessing(file)) {
      return this.contentTypeAllowed(file)
        ? null
        : this.i18nFormat("js.type_not_allowed", "%{type} is not allowed. Allowed types: %{types}", { type: file.type || this.i18nText("js.unknown_type", "Unknown type"), types: this.allowedContentTypePatterns().join(", ") })
    }

    return this.validationError(file)
  }

  deferSizeValidationUntilAfterProcessing(file) {
    return shouldPreprocessImageFile(file, this.imageProcessingOptions())
  }

  contentTypeAllowed(file) {
    const allowed = this.allowedContentTypePatterns()
    return allowed.length === 0 || allowed.some((pattern) => this.matchesContentType(pattern, file.type))
  }

  maxFilesError() {
    const noun = this.maxFilesCountValue === 1
      ? this.i18nText("js.file_noun.one", "file")
      : this.i18nText("js.file_noun.other", "files")
    return this.i18nFormat(
      "js.max_files_up_to",
      "You can upload up to %{count} %{noun} at a time",
      { count: this.maxFilesCountValue, noun }
    )
  }

  matchesContentType(pattern, contentType) {
    if (pattern.endsWith("/*")) return contentType.startsWith(pattern.replace(/\*$/, ""))
    return pattern === contentType
  }

  allowedContentTypePatterns() {
    return (this.allowedContentTypesValue || "").split(",").map((value) => value.trim()).filter(Boolean)
  }

  queueableEntryCount() {
    return this.files.filter((entry) => entry.status !== "invalid").length
  }

  renderQueue() {
    this.queueTarget.innerHTML = ""
    if (this.files.length === 0) {
      this.queueTarget.classList.add("hidden")
      return
    }

    this.queueTarget.classList.remove("hidden")
    this.files.forEach((entry) => this.queueTarget.insertAdjacentHTML("beforeend", this.entryTemplate(entry)))
    this.maybeFinalize()
  }

  renderEntry(entry) {
    const node = this.queueTarget.querySelector(`[data-entry-id='${entry.id}']`)
    if (node) {
      const template = document.createElement("template")
      template.innerHTML = this.entryTemplate(entry).trim()

      const nextNode = template.content.firstElementChild
      const currentContent = node.querySelector("[data-entry-content]")
      const nextContent = nextNode?.querySelector("[data-entry-content]")

      if (currentContent && nextContent) {
        currentContent.replaceWith(nextContent)
      } else if (nextNode) {
        node.replaceWith(nextNode)
      }
    } else {
      this.renderQueue()
    }
  }

  handleProviderMessage(event) {
    if (event.origin !== window.location.origin) return

    const payload = event.data || {}
    this.handleProviderPayload(payload)
  }

  handleProviderStorage(event) {
    if (event.key !== PROVIDER_EVENT_STORAGE_KEY || !event.newValue) return

    try {
      const parsed = JSON.parse(event.newValue)
      this.handleProviderPayload(parsed?.payload || {})
    } catch (_error) {
    }
  }

  handleProviderChannelMessage(event) {
    this.handleProviderPayload(event.data || {})
  }

  handleProviderPayload(payload) {
    if (payload.namespace !== "recording-studio-attachable") return

    if (payload.type === "provider-auth-complete") {
      if (payload.modalId) {
        this.reloadProviderFrame(payload)
        return
      }

      if (payload.providerKey) {
        this.relaunchProvider(payload.providerKey)
      }
      return
    }

    if (payload.type === "provider-auth-error") {
      this.setProviderStatus(payload.error || this.i18nText("js.authentication_failed", "Authentication failed."), "error")
      return
    }

    if (payload.type === "provider-import-complete") {
      // Other uploaders on the page hear the same message. Ignore one that
      // belongs to a provider modal this uploader did not render.
      if (payload.modalId && !this.findProviderFrame(payload.modalId)) return

      this.closeProviderModal(payload.modalId)
      if (payload.redirectPath || this.eventSuccessBehavior()) {
        this.finishUpload({ attachments: payload.attachments || [], redirectPath: payload.redirectPath })
      }
    }
  }

  relaunchProvider(providerKey) {
    return relaunchUploadProvider(this, providerKey)
  }

  reloadProviderFrame(payload) {
    const frame = this.findProviderFrame(payload.modalId)
    if (!frame) return

    const nextUrl = payload.reloadUrl || frame.dataset.sourceUrl || frame.getAttribute("src")
    if (!nextUrl) return

    frame.dataset.sourceUrl = nextUrl
    frame.setAttribute("src", nextUrl)
  }

  closeProviderModal(modalId) {
    if (!modalId) return

    const modal = this.element.querySelector(`#${this.cssEscape(modalId)}`)
    if (!modal) return

    const controller = this.application.getControllerForElementAndIdentifier(modal, "flat-pack--modal")
    if (controller) {
      controller.close()
    }
  }

  // Lookups stay inside this uploader so a page and a modal can share one document.
  findProviderFrame(modalId) {
    if (!modalId) return null

    return this.element.querySelector(
      `[data-provider-modal-frame][data-provider-modal-id='${this.cssEscape(modalId)}']`
    )
  }

  cssEscape(value) {
    const text = String(value)
    return window.CSS?.escape ? window.CSS.escape(text) : text.replace(/[^\w-]/g, "\\$&")
  }

  csrfToken() {
    return document.querySelector("meta[name='csrf-token']")?.content || this.csrfTokenValue || ""
  }

  eventSuccessBehavior() {
    return this.successBehaviorValue === "event"
  }

  // redirect: leave the page, as the standalone upload screen always has.
  // event: stay put, announce attachable:uploaded, and close the host modal.
  finishUpload({ attachments = [], redirectPath = null } = {}) {
    if (!this.eventSuccessBehavior()) {
      if (redirectPath) window.location.href = redirectPath
      return
    }

    this.element.dispatchEvent(new CustomEvent("attachable:uploaded", {
      bubbles: true,
      detail: { attachments, redirectPath }
    }))
    this.resetQueue()
    this.closeHostModal()
  }

  resetQueue() {
    this.clearAllRemoteStageTimers()
    this.files.forEach((entry) => this.revokePreview(entry))
    this.files = []
    this.renderQueue()
  }

  closeHostModal() {
    const modal = this.element.closest("[data-controller~='flat-pack--modal']")
    if (!modal) return

    this.application.getControllerForElementAndIdentifier(modal, "flat-pack--modal")?.close()
  }

  async fetchProviderBootstrap(bootstrapUrl) {
    const response = await fetch(bootstrapUrl, {
      credentials: "same-origin",
      headers: {
        Accept: "application/json",
        "X-Requested-With": "XMLHttpRequest"
      }
    })
    const payload = await readProviderBootstrapPayload(response)
    if (!response.ok) {
      throw providerBootstrapError(
        payload,
        response,
        this.i18nText("js.could_not_load_bootstrap", "Could not load provider bootstrap data.")
      )
    }

    return payload
  }

  handleProviderBootstrapError(error, button, { announce = true } = {}) {
    if (button && (error?.status === 403 || error?.status === 422)) {
      button.disabled = true
    }

    if (!announce) return

    this.setProviderStatus(
      error?.message || this.i18nText("js.could_not_load_bootstrap", "Could not load provider bootstrap data."),
      "error"
    )
  }

  openPopup(url, name = "recording-studio-attachable-provider-auth") {
    const width = 640
    const height = 760
    const left = Math.max(window.screenX + (window.outerWidth - width) / 2, 0)
    const top = Math.max(window.screenY + (window.outerHeight - height) / 2, 0)
    const features = [
      "popup=yes",
      `width=${width}`,
      `height=${height}`,
      `left=${Math.round(left)}`,
      `top=${Math.round(top)}`,
      "resizable=yes",
      "scrollbars=yes"
    ].join(",")

    const popup = window.open(url, name, features)
    if (popup) popup.focus()
    return popup
  }

  setProviderStatus(message, kind = "info") {
    let region = this.element.querySelector("[data-provider-status-region]")
    if (!region) {
      region = document.createElement("p")
      region.dataset.providerStatusRegion = "true"
      region.className = "text-sm"
      const anchor = this.element.querySelector(".flat-pack-input-wrapper")
      if (anchor) {
        anchor.insertAdjacentElement("afterend", region)
      } else {
        this.element.appendChild(region)
      }
    }

    region.textContent = message
    region.classList.remove("hidden", "text-red-600", "text-(--surface-muted-content-color)")
    region.classList.add(kind === "error" ? "text-red-600" : "text-(--surface-muted-content-color)")
  }

  clearProviderStatus() {
    const region = this.element.querySelector("[data-provider-status-region]")
    if (!region) return

    region.textContent = ""
    region.classList.add("hidden")
  }

  maybeFinalize() {
    if (this.finalizeRequestInFlight || !this.queueSettled()) return
    if (this.finalizableEntries().length === 0) return

    this.finalize()
  }

  finalizableEntries() {
    return this.files.filter((entry) => ["uploaded", "selected"].includes(entry.status))
  }

  queueSettled() {
    return this.files.every((entry) => !["pending", "processing", "uploading", "finalizing", "importing", "attaching"].includes(entry.status))
  }

  async preprocessEntryFile(entry) {
    const result = await preprocessImageFile(entry.file, this.imageProcessingOptions())
    if (!result.transformed) return

    this.revokePreview(entry)
    entry.file = result.file
    entry.previewUrl = entry.file.type.startsWith("image/") ? URL.createObjectURL(entry.file) : null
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

  entryTemplate(entry) {
    const preview = entry.previewUrl
      ? `<img src="${this.escapeAttribute(entry.previewUrl)}" alt="" class="h-12 w-12 rounded object-cover" />`
      : `<div class="flex h-12 w-12 items-center justify-center rounded bg-(--surface-muted-background-color) px-1 text-[10px] font-medium uppercase tracking-wide">${this.escapeHtml(this.entryBadge(entry))}</div>`
    const progress = entry.status === "processing"
      ? `<p class="text-xs text-(--surface-muted-content-color)">${this.escapeHtml(this.i18nText("js.optimizing_before_upload", "Optimizing image before upload…"))}</p>`
      : this.remoteProgressVisible(entry)
        ? this.indeterminateProgressTemplate(entry)
      : entry.status === "uploading" || entry.progress > 0
        ? this.progressTemplateHtml({
            value: entry.progress,
            label: this.i18nFormat("js.uploading_name", "Uploading %{name}", { name: this.entryName(entry) })
          })
        : ""
    const error = entry.error ? `<p class="text-xs text-red-600">${this.escapeHtml(entry.error)}</p>` : ""
    const retry = entry.status === "failed" ? `<button type="button" data-action="recording-studio-attachable--upload#retry" data-id="${entry.id}" class="text-xs underline">${this.escapeHtml(this.i18nText("js.retry", "Retry"))}</button>` : ""
    const remove = this.removeButtonTemplateValue
      .replace("__ENTRY_ID__", this.escapeAttribute(entry.id))
      .replace("__REMOVE_LABEL__", this.escapeAttribute(this.i18nFormat("js.remove_name_from_queue", "Remove %{name} from upload queue", { name: this.entryName(entry) })))
      .replace("__REMOVE_TITLE__", this.escapeAttribute(this.i18nText("js.remove_from_queue", "Remove from upload queue")))

    return `
      <div data-entry-id="${entry.id}" class="relative rounded-lg border border-(--surface-border-color) p-4 pr-12">
        ${remove}
        <div data-entry-content class="flex items-start gap-4">
          ${preview}
          <div class="min-w-0 flex-1 space-y-2">
            <div class="min-w-0">
              <p class="truncate font-medium">${this.escapeHtml(this.entryName(entry))}</p>
              <p class="text-xs text-(--surface-muted-content-color)">${this.entryMeta(entry)}</p>
            </div>
            ${progress}
            ${error}
          </div>
          <div class="flex flex-col items-end gap-2 pt-6">
            ${retry}
          </div>
        </div>
      </div>
    `
  }

  revokePreview(entry) {
    if (entry?.previewUrl) URL.revokeObjectURL(entry.previewUrl)
  }

  scheduleRemoteAttachStage(entry) {
    this.clearRemoteStageTimer(entry.id)
    const timer = window.setTimeout(() => {
      if (!entry || entry.status !== "importing") return

      entry.status = "attaching"
      this.renderEntry(entry)
      this.remoteStageTimers.delete(entry.id)
    }, 900)

    this.remoteStageTimers.set(entry.id, timer)
  }

  clearRemoteStageTimer(entryId) {
    const timer = this.remoteStageTimers.get(entryId)
    if (timer) window.clearTimeout(timer)
    this.remoteStageTimers.delete(entryId)
  }

  clearAllRemoteStageTimers() {
    this.remoteStageTimers.forEach((timer) => window.clearTimeout(timer))
    this.remoteStageTimers.clear()
  }

  entryName(entry) {
    return entry.name || entry.file?.name || entry.providerPayload?.id || this.i18nText("js.remote_file", "Remote file")
  }

  entryMeta(entry) {
    if (entry.providerPayload) {
      return `${this.providerDisplayName(entry.providerKey)} · ${this.remoteStatusLabel(entry)}`
    }

    const status = entry.status
    if (entry.file) {
      return `${this.fileSizeLabel(entry.file.size)} · ${status}`
    }

    const size = Number(entry.byteSize)
    const sizeLabel = Number.isFinite(size) && size > 0 ? this.fileSizeLabel(size) : this.i18nText("js.cloud_import", "Cloud import")
    return `${sizeLabel} · ${status}`
  }

  fileSizeLabel(bytes) {
    return this.i18nFormat("js.file_size", "%{size} KB", { size: Math.round(Number(bytes) / 1024) })
  }

  entryBadge(entry) {
    if (!entry.providerPayload) return this.i18nText("js.file_badge", "FILE")

    return this.providerBadge(entry.providerKey)
  }

  providerBadge(providerKey) {
    const words = this.providerDisplayName(providerKey).split(/\s+/).filter(Boolean)
    if (words.length > 1) return words[words.length - 1].slice(0, 5).toUpperCase()

    return (words[0] || this.i18nText("js.cloud", "Cloud")).slice(0, 5).toUpperCase()
  }

  providerDisplayName(providerKey) {
    return String(providerKey || this.i18nText("js.cloud", "Cloud"))
      .split(/[_-]+/)
      .filter(Boolean)
      .map((part) => part.charAt(0).toUpperCase() + part.slice(1))
      .join(" ")
  }

  remoteProgressVisible(entry) {
    return entry.providerPayload && ["importing", "attaching"].includes(entry.status)
  }

  remoteStatusLabel(entry) {
    switch (entry.status) {
      case "selected":
        return this.i18nText("js.import_queued", "Import queued")
      case "importing":
        return this.i18nFormat(
          "js.importing_from",
          "Importing from %{provider}",
          { provider: this.providerDisplayName(entry.providerKey) }
        )
      case "attaching":
        return this.i18nText("js.creating_attachment", "Creating attachment")
      case "attached":
        return this.i18nText("js.import_complete", "Import complete")
      case "failed":
        return this.i18nText("js.import_failed", "Import failed")
      default:
        return this.i18nText("js.ready_to_import", "Ready to import")
    }
  }

  indeterminateProgressTemplate(entry) {
    return this.progressTemplateHtml({
      value: this.remoteProgressValue(entry),
      label: this.remoteStatusLabel(entry)
    })
  }

  remoteProgressValue(entry) {
    switch (entry.status) {
      case "selected":
        return 0
      case "importing":
        return 45
      case "attaching":
        return 85
      case "attached":
        return 100
      case "failed":
        return 0
      default:
        return 0
    }
  }

  progressTemplateHtml({ value = 0, max = 100, label = this.i18nText("js.progress", "Progress") } = {}) {
    if (!this.hasProgressTemplateTarget) return ""

    const template = this.progressTemplateTarget.content.firstElementChild
    if (!template) return ""

    const nextNode = template.cloneNode(true)
    const normalizedValue = Number.isFinite(Number(value)) ? Math.max(0, Math.min(Number(value), Number(max) || 100)) : 0
    const normalizedMax = Number(max) > 0 ? Number(max) : 100
    const percentage = normalizedMax > 0 ? Math.min((normalizedValue / normalizedMax) * 100, 100) : 0
    const progressBar = nextNode.querySelector("[role='progressbar']")
    const labelNode = nextNode.querySelector(".text-sm.font-medium")
    const fillNode = progressBar?.firstElementChild

    if (progressBar) {
      progressBar.setAttribute("aria-valuenow", String(normalizedValue))
      progressBar.setAttribute("aria-valuemin", "0")
      progressBar.setAttribute("aria-valuemax", String(normalizedMax))
      progressBar.setAttribute("aria-label", label)
    }

    if (labelNode) {
      labelNode.textContent = label
    }

    if (fillNode) {
      fillNode.style.width = `${percentage}%`
    }

    return nextNode.outerHTML
  }

  normalizedProviderPayload(selection) {
    const payload = { ...selection }
    delete payload.name
    delete payload.description
    delete payload.byteSize
    delete payload.size
    delete payload.mimeType
    delete payload.mime_type
    delete payload.type

    return payload
  }

  serializedEntry(entry) {
    const payload = {
      name: entry.name,
      description: entry.description
    }

    if (entry.providerPayload) {
      return {
        ...payload,
        provider_key: entry.providerKey,
        provider_payload: entry.providerPayload,
        content_type: entry.contentType || undefined
      }
    }

    return {
      ...payload,
      signed_blob_id: entry.signedBlobId
    }
  }

  escapeHtml(value) {
    const div = document.createElement("div")
    div.textContent = String(value || "")
    return div.innerHTML
  }

  escapeAttribute(value) {
    return this.escapeHtml(value).replace(/"/g, "&quot;")
  }
}
