import { DirectUpload } from "@rails/activestorage"
import { Controller } from "@hotwired/stimulus"
import { application } from "controllers/application"
import { getUploadProviderLauncher, onUploadProviderLaunchersChanged, relaunchUploadProvider } from "controllers/recording_studio_attachable/provider_launchers"
import { preprocessImageFile } from "controllers/recording_studio_attachable/image_preprocessing"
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
  static targets = [
    "editorHost",
    "fileInput",
    "status",
    "uploadQueue",
    "progressTemplate"
  ]

  static values = {
    i18n: Object,
    uploadUrl: String,
    directUploadUrl: String,
    modalId: String,
    multipleSelection: Boolean,
    maxFileSize: Number,
    imageProcessingEnabled: Boolean,
    imageProcessingMaxWidth: Number,
    imageProcessingMaxHeight: Number,
    imageProcessingQuality: Number,
    maxImagePixels: Number,
    maxImageLongestSide: Number,
    imageTooLargeMessage: String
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
    this.activeEditor = null
    this.uploadEntries = []
    this.providerUploadTimers = new Map()
    this.providerButtonsByKey = new Map()
    this.handleProviderMessage = this.handleProviderMessage.bind(this)
    this.handleProviderStorage = this.handleProviderStorage.bind(this)
    this.handleProviderChannelMessage = this.handleProviderChannelMessage.bind(this)
    this.boundPickerConfirmed = (event) => this.pickerConfirmed(event)

    this.syncFileInputMode()
    this.syncPickerSelectionMode()
    this.element.addEventListener("flat-pack:picker:confirm", this.boundPickerConfirmed)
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
    this.clearProviderUploadTimers()
    this.clientPickerButtons().forEach((button) => {
      delete button.dataset.providerPrefetchBound
    })
    this.pickerPrefetchAbort?.abort()
    this.stopLauncherWatch?.()

    this.element.removeEventListener("flat-pack:picker:confirm", this.boundPickerConfirmed)
    window.removeEventListener("message", this.handleProviderMessage)
    window.removeEventListener("storage", this.handleProviderStorage)

    if (this.providerEventChannel) {
      this.providerEventChannel.removeEventListener("message", this.handleProviderChannelMessage)
      this.providerEventChannel.close()
      this.providerEventChannel = null
    }
  }

  openPicker(event) {
    if (event) event.preventDefault()

    this.activeEditor = null
    this.openModalAndLoad()
  }

  openSinglePicker(event) {
    if (event) {
      event.preventDefault()
      this.closeModeMenu(event)
    }

    this.activeEditor = null
    this.setMultipleSelectionMode(false)
    this.openModalAndLoad()
  }

  openMultiplePicker(event) {
    if (event) {
      event.preventDefault()
      this.closeModeMenu(event)
    }

    this.activeEditor = null
    this.setMultipleSelectionMode(true)
    this.openModalAndLoad()
  }

  async launchProvider(event) {
    if (event) event.preventDefault()

    const button = event.currentTarget
    const { providerKey, providerStrategy } = button.dataset
    if (providerKey) this.providerButtonsByKey.set(providerKey, button)

    if (providerStrategy === "client_picker") {
      await this.launchClientPicker(button, { gesture: true })
    }
  }

  async launchClientPicker(button, { gesture = false } = {}) {
    const launcherName = button.dataset.providerLauncher
    const launcher = getUploadProviderLauncher(launcherName)
    if (!launcher) {
      this.showStatus(this.i18nText("js.provider_unavailable", "This upload provider is not available on this page."))
      return
    }

    this.showStatus("")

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
      this.showStatus(error?.message || this.i18nText("js.could_not_open_picker", "Could not open the provider picker."))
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

  openPickerFromToolbar(event) {
    event.preventDefault()

    this.activeEditor = event.detail?.editor || this.editorController()?.editor || null
    this.setMultipleSelectionMode(false)
    this.openModalAndLoad()
  }

  browseUpload(event) {
    if (event) event.preventDefault()

    this.syncFileInputMode()
    this.fileInputTarget.click()
  }

  uploadSelected() {
    const files = Array.from(this.fileInputTarget.files || [])
    if (files.length === 0) return

    const selectedFiles = this.multipleSelectionEnabled() ? files : [files[0]]
    this.directUploadFiles(selectedFiles)
  }

  pickerConfirmed(event) {
    const selection = event.detail?.selection
    if (!Array.isArray(selection) || selection.length === 0) return

    selection.forEach((item) => {
      const attachment = this.attachmentFromPickerItem(item)
      if (attachment) this.dispatchSelection(attachment)
    })
    this.modalController()?.close?.()
  }

  attachmentFromPickerItem(item) {
    const payload = item?.payload
    if (!payload || typeof payload !== "object") return null

    return payload
  }

  dispatchSelection(attachment) {
    this.dispatch("selected", { detail: { attachment } })

    this.insertAttachment(attachment)
  }

  insertAttachment(attachment) {
    const editor = this.activeEditor || this.editorController()?.editor
    if (editor) {
      const variantUrls = attachment.variant_urls || {}
      const originalSrc = attachment.insert_url
      const smallSrc = variantUrls.small || originalSrc
      const mediumSrc = variantUrls.medium || originalSrc
      const largeSrc = variantUrls.large || originalSrc

      editor.chain().focus().setImage({
        src: smallSrc,
        alt: attachment.alt || attachment.name,
        attachmentId: attachment.id,
        showPath: attachment.show_path,
        originalSrc,
        smallSrc,
        mediumSrc,
        largeSrc,
        display: "small",
        align: "left",
      }).run()
    }
  }

  modalController() {
    if (!this.hasModalIdValue) return null

    const modalElement = document.getElementById(this.modalIdValue)
    if (!modalElement) return null

    return application.getControllerForElementAndIdentifier(modalElement, "flat-pack--modal")
  }

  editorController() {
    if (!this.hasEditorHostTarget) return null

    const fieldWrapper = this.editorHostTarget.querySelector('[data-controller~="flat-pack--text-area"]')
    if (!fieldWrapper) return null

    return application.getControllerForElementAndIdentifier(fieldWrapper, "flat-pack--text-area")
  }
  async directUploadFiles(files) {
    const attachments = []
    this.uploadEntries = files.map((file) => this.buildUploadEntry(file))
    this.renderUploadQueue()

    try {
      for (const [index, file] of files.entries()) {
        const entry = this.uploadEntries[index]
        if (entry) {
          entry.status = "processing"
          this.renderUploadEntry(entry)
        }

        const dimensionError = await dimensionErrorForFile(file, this.imageLimitOptions())
        if (dimensionError) {
          if (entry) {
            entry.status = "invalid"
            entry.error = dimensionError
            this.renderUploadEntry(entry)
          }
          continue
        }

        const processed = await preprocessImageFile(file, this.imageProcessingOptions())
        const uploadFile = processed.file
        if (entry) {
          entry.file = uploadFile
          entry.name = uploadFile.name
          entry.status = "uploading"
          entry.progress = 0
          entry.processingComplete = processed.transformed
          this.renderUploadEntry(entry)
        }
        this.showStatus(
          processed.transformed
            ? this.i18nFormat("js.optimizing_complete_uploading", "Optimizing complete. Uploading %{name}…", { name: uploadFile.name })
            : files.length > 1
              ? this.i18nFormat("picker.uploading_of_name", "Uploading %{index} of %{total}: %{name}…", { index: index + 1, total: files.length, name: uploadFile.name })
              : this.i18nFormat("picker.uploading_name", "Uploading: %{name}…", { name: uploadFile.name })
        )

        const blob = await this.directUploadBlob(uploadFile, entry)
        if (entry) {
          entry.status = "uploaded"
          entry.progress = 100
          this.renderUploadEntry(entry)
        }
        attachments.push({
          signed_blob_id: blob.signed_id,
          name: this.defaultAttachmentName(uploadFile)
        })
      }

      if (attachments.length === 0) {
        const refused = this.uploadEntries.find((entry) => entry.status === "invalid")
        this.showStatus(refused?.error || this.imageTooLargeMessageValue)
        return
      }

      const createdAttachments = await this.createAttachments(attachments)

      createdAttachments.forEach((attachment) => this.dispatchSelection(attachment))

      this.showStatus(this.addedImagesStatus(createdAttachments.length))
      this.clearUploadQueue()
      this.refreshPickerResults()
      this.modalController()?.close?.()
    } catch (uploadError) {
      const failure = uploadError.message || this.i18nText("js.upload_failed", "Upload failed")
      const failedEntry = this.uploadEntries.find((entry) => ["processing", "uploading"].includes(entry.status))
      if (failedEntry) {
        failedEntry.status = "failed"
        failedEntry.error = failure
        this.renderUploadEntry(failedEntry)
      }
      this.showStatus(failure)
    } finally {
      this.fileInputTarget.value = ""
    }
  }

  async addProviderSelections(providerKey, selections) {
    const attachments = Array.from(selections || []).map((selection) => ({
      provider_key: providerKey,
      provider_payload: this.normalizedProviderPayload(selection),
      name: selection.name || selection.id || this.i18nText("js.remote_file", "Remote file"),
      description: selection.description || ""
    }))

    this.uploadEntries = Array.from(selections || []).map((selection) => this.buildProviderUploadEntry(selection))
    this.renderUploadQueue()
    this.startProviderUploadSimulation()

    try {
      const createdAttachments = await this.createAttachments(attachments, providerKey)
      this.clearProviderUploadTimers()

      this.uploadEntries.forEach((entry) => {
        entry.status = "uploaded"
        entry.progress = 100
        this.renderUploadEntry(entry)
      })

      createdAttachments.forEach((attachment) => this.dispatchSelection(attachment))

      this.showStatus(this.addedImagesStatus(createdAttachments.length))
      this.clearUploadQueue()
      this.refreshPickerResults()
      this.modalController()?.close?.()
    } catch (uploadError) {
      this.clearProviderUploadTimers()

      this.uploadEntries.forEach((entry) => {
        if (entry.status === "uploading") {
          entry.status = "failed"
          entry.error = uploadError.message || this.i18nText("picker.unable_to_add_image", "Unable to add image")
          this.renderUploadEntry(entry)
        }
      })

      this.showStatus(uploadError.message || this.i18nText("picker.unable_to_add_image", "Unable to add image"))
    }
  }

  directUploadBlob(file, entry = null) {
    return new Promise((resolve, reject) => {
      const upload = new DirectUpload(file, this.directUploadUrlValue, entry
        ? { directUploadWillStoreFileWithXHR: (request) => this.bindUploadProgress(request, entry) }
        : {})

      upload.create((error, blob) => {
        if (error) {
          reject(error)
          return
        }

        resolve(blob)
      })
    })
  }

  bindUploadProgress(request, entry) {
    request.upload.addEventListener("progress", (event) => {
      if (!event.lengthComputable) return

      entry.progress = Math.round((event.loaded / event.total) * 100)
      this.renderUploadEntry(entry)
    })
  }

  async createAttachments(attachments, providerKey = null) {
    const response = await fetch(this.uploadUrlValue, {
      method: "POST",
      credentials: "same-origin",
      headers: {
        Accept: "application/json",
        "Content-Type": "application/json",
        "X-CSRF-Token": this.csrfToken()
      },
      body: JSON.stringify({
        attachment_import: {
          provider_key: providerKey,
          attachments
        }
      })
    })

    const payload = await response.json()
    if (!response.ok) {
      throw new Error(payload.error || this.i18nText("picker.unable_to_add_image", "Unable to add image"))
    }

    const createdAttachments = payload.attachments || []
    if (createdAttachments.length === 0) {
      throw new Error(this.i18nText("picker.upload_completed_without_attachment", "Upload completed without an attachment payload"))
    }

    return createdAttachments
  }

  handleProviderMessage(event) {
    if (event.origin !== window.location.origin) return

    this.handleProviderPayload(event.data || {})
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
      if (payload.providerKey) {
        this.relaunchProvider(payload.providerKey)
      }
      return
    }

    if (payload.type === "provider-auth-error") {
      this.showStatus(payload.error || this.i18nText("js.authentication_failed", "Authentication failed."))
    }
  }

  relaunchProvider(providerKey) {
    return relaunchUploadProvider(this, providerKey)
  }

  fetchProviderBootstrap(bootstrapUrl) {
    return fetch(bootstrapUrl, {
      credentials: "same-origin",
      headers: {
        Accept: "application/json",
        "X-Requested-With": "XMLHttpRequest"
      }
    }).then(async (response) => {
      const payload = await readProviderBootstrapPayload(response)
      if (!response.ok) {
        throw providerBootstrapError(
          payload,
          response,
          this.i18nText("js.could_not_load_bootstrap", "Could not load provider bootstrap data.")
        )
      }

      return payload
    })
  }

  handleProviderBootstrapError(error, button, { announce = true } = {}) {
    if (button && (error?.status === 403 || error?.status === 422)) {
      button.disabled = true
    }

    if (!announce) return

    this.showStatus(error?.message || this.i18nText("js.could_not_load_bootstrap", "Could not load provider bootstrap data."))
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

  setProviderStatus(message) {
    this.showStatus(message)
  }

  clearProviderStatus() {
    this.showStatus("")
  }

  normalizedProviderPayload(selection) {
    return {
      id: selection.id,
      resource_key: selection.resource_key || selection.resourceKey
    }
  }

  showStatus(message) {
    if (!this.hasStatusTarget) return

    this.statusTarget.textContent = message
    this.statusTarget.classList.toggle("hidden", !message)
  }

  defaultAttachmentName(file) {
    return file.name.replace(/\.[^.]+$/, "") || file.name
  }

  buildUploadEntry(file) {
    return {
      id: crypto.randomUUID(),
      file,
      name: file.name,
      progress: 0,
      status: "pending",
      error: null,
      processingComplete: false
    }
  }

  buildProviderUploadEntry(selection) {
    return {
      id: crypto.randomUUID(),
      name: selection.name || selection.id || this.i18nText("js.remote_file", "Remote file"),
      progress: 12,
      status: "uploading",
      error: null,
      processingComplete: false
    }
  }

  startProviderUploadSimulation() {
    this.uploadEntries.forEach((entry, index) => {
      entry.progress = 12
      this.renderUploadEntry(entry)
      this.scheduleProviderUploadStep(entry, [32, 56, 78, 90], 320 + (index * 120))
    })
  }

  scheduleProviderUploadStep(entry, remainingSteps, delay = 320) {
    this.clearProviderUploadTimer(entry.id)
    if (remainingSteps.length === 0) return

    const timerId = window.setTimeout(() => {
      if (entry.status !== "uploading") return

      entry.progress = remainingSteps[0]
      this.renderUploadEntry(entry)
      this.scheduleProviderUploadStep(entry, remainingSteps.slice(1), 420)
    }, delay)

    this.providerUploadTimers.set(entry.id, timerId)
  }

  clearProviderUploadTimer(entryId) {
    const timerId = this.providerUploadTimers.get(entryId)
    if (!timerId) return

    window.clearTimeout(timerId)
    this.providerUploadTimers.delete(entryId)
  }

  clearProviderUploadTimers() {
    this.providerUploadTimers.forEach((timerId) => window.clearTimeout(timerId))
    this.providerUploadTimers.clear()
  }

  renderUploadQueue() {
    if (!this.hasUploadQueueTarget) return

    this.uploadQueueTarget.innerHTML = ""
    this.uploadQueueTarget.classList.toggle("hidden", this.uploadEntries.length === 0)
    this.uploadEntries.forEach((entry) => {
      this.uploadQueueTarget.insertAdjacentHTML("beforeend", this.uploadEntryTemplate(entry))
    })
  }

  renderUploadEntry(entry) {
    if (!this.hasUploadQueueTarget) return

    const node = this.uploadQueueTarget.querySelector(`[data-upload-entry-id='${entry.id}']`)
    if (!node) {
      this.renderUploadQueue()
      return
    }

    const template = document.createElement("template")
    template.innerHTML = this.uploadEntryTemplate(entry).trim()

    const nextNode = template.content.firstElementChild
    const currentContent = node.querySelector("[data-upload-entry-content]")
    const nextContent = nextNode?.querySelector("[data-upload-entry-content]")

    if (currentContent && nextContent) {
      currentContent.replaceWith(nextContent)
    } else if (nextNode) {
      node.replaceWith(nextNode)
    }
  }

  clearUploadQueue() {
    this.clearProviderUploadTimers()
    this.uploadEntries = []
    if (!this.hasUploadQueueTarget) return

    this.uploadQueueTarget.innerHTML = ""
    this.uploadQueueTarget.classList.add("hidden")
  }

  uploadEntryTemplate(entry) {
    const progress = entry.status === "processing"
      ? this.progressTemplateHtml({
          value: 0,
          label: this.i18nFormat("js.uploading_name", "Uploading %{name}", { name: this.entryName(entry) }),
          hideLabel: true
        })
      : entry.status === "uploading" || entry.progress > 0
        ? this.progressTemplateHtml({
            value: entry.progress,
            label: this.i18nFormat("js.uploading_name", "Uploading %{name}", { name: this.entryName(entry) }),
            hideLabel: true
          })
        : entry.status === "uploaded"
          ? this.progressTemplateHtml({
              value: 100,
              label: this.i18nFormat("picker.uploaded_name", "%{name} uploaded", { name: this.entryName(entry) }),
              hideLabel: true
            })
          : ""
    const error = entry.error ? `<p class="text-xs text-red-600">${this.escapeHtml(entry.error)}</p>` : ""

    return `
      <div data-upload-entry-id="${entry.id}" class="rounded-xl border border-(--surface-border-color) bg-(--surface-muted-background-color) px-4 py-3">
        <div data-upload-entry-content class="space-y-2">
          ${progress}
          ${error}
        </div>
      </div>
    `
  }

  addedImagesStatus(count) {
    const key = count === 1 ? "picker.added.one" : "picker.added.other"
    const fallback = count === 1 ? "Added %{count} image" : "Added %{count} images"
    return this.i18nFormat(key, fallback, { count })
  }

  entryName(entry) {
    return entry.file?.name || entry.name || this.i18nText("picker.image_name", "Image")
  }

  progressTemplateHtml({ value = 0, max = 100, label = this.i18nText("js.progress", "Progress"), hideLabel = false } = {}) {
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
      labelNode.classList.toggle("hidden", hideLabel)
      labelNode.setAttribute("aria-hidden", hideLabel ? "true" : "false")
    }

    if (fillNode) {
      fillNode.style.width = `${percentage}%`
    }

    return nextNode.outerHTML
  }

  escapeHtml(value) {
    return String(value)
      .replaceAll("&", "&amp;")
      .replaceAll("<", "&lt;")
      .replaceAll(">", "&gt;")
      .replaceAll('"', "&quot;")
      .replaceAll("'", "&#39;")
  }

  csrfToken() {
    return document.querySelector('meta[name="csrf-token"]')?.content || ""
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

  multipleSelectionEnabled() {
    return this.multipleSelectionValue
  }

  setMultipleSelectionMode(enabled) {
    this.multipleSelectionValue = enabled
    this.syncFileInputMode()
    this.syncPickerSelectionMode()
    this.pickerController()?.clearSelection()
  }

  syncPickerSelectionMode() {
    const multiple = this.multipleSelectionEnabled()
    const element = this.pickerElement()
    if (element) {
      element.setAttribute("data-flat-pack--picker-selection-mode-value", multiple ? "multiple" : "single")
      element.setAttribute("data-flat-pack--picker-auto-confirm-value", multiple ? "false" : "true")
    }

    const picker = this.pickerController()
    if (!picker) return

    picker.selectionModeValue = multiple ? "multiple" : "single"
    picker.autoConfirmValue = !multiple
  }

  syncFileInputMode() {
    if (!this.hasFileInputTarget) return

    this.fileInputTarget.multiple = this.multipleSelectionEnabled()
  }

  pickerElement() {
    if (!this.hasModalIdValue) return null

    const modalElement = document.getElementById(this.modalIdValue)
    if (!modalElement) return null

    return modalElement.querySelector("[data-controller~='flat-pack--picker']")
  }

  pickerController() {
    const element = this.pickerElement()
    if (!element) return null

    return application.getControllerForElementAndIdentifier(element, "flat-pack--picker")
  }

  refreshPickerResults() {
    const picker = this.pickerController()
    if (!picker) return

    const input = picker.hasSearchInputTarget ? picker.searchInputTarget : null
    const field = input instanceof HTMLInputElement ? input : input?.querySelector?.("input")
    picker.search({ target: { value: field?.value || "" } })
  }

  openModalAndLoad() {
    this.syncPickerSelectionMode()
    this.pickerController()?.clearSelection()
    this.clearUploadQueue()
    this.showStatus("")
    this.modalController()?.open?.()
  }

  closeModeMenu(event) {
    event.currentTarget.closest("details")?.removeAttribute("open")
  }
}
