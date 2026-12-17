import { Controller } from "@hotwired/stimulus"

// Opens the standard upload page inside a FlatPack modal.
// The modal body is a lazy turbo frame. Its src is set on the first open so
// nothing loads until someone asks to upload. FlatPack then moves the open
// modal onto document.body, so attachable:uploaded does not bubble back to
// this wrapper. Listen on document and match the modal this button owns.
// After the upload, reload the named host Turbo frame, or the current page.
export default class extends Controller {
  static targets = ["frame"]
  static values = {
    src: String,
    refreshFrame: String
  }

  connect() {
    this.onUploaded = (event) => this.uploaded(event)
    document.addEventListener("attachable:uploaded", this.onUploaded)
  }

  disconnect() {
    document.removeEventListener("attachable:uploaded", this.onUploaded)
  }

  load() {
    const frame = this.frameElement()
    if (!frame || !this.srcValue) return
    if (frame.getAttribute("src")) return

    frame.setAttribute("src", this.srcValue)
  }

  uploaded(event) {
    if (!this.ownsUpload(event)) return

    event.stopPropagation()
    // finishUpload still clears the queue and closes the modal on this turn.
    // Refresh once that returns so the uploader is not removed mid-call.
    queueMicrotask(() => {
      this.resetFrame()
      this.refreshHost()
    })
  }

  ownsUpload(event) {
    const modal = event.target?.closest?.("[data-controller~='flat-pack--modal']")
    if (!modal?.id) return false

    return modal.id === this.modalId()
  }

  modalId() {
    const modal = this.element.querySelector("[data-controller~='flat-pack--modal']")
    if (modal?.id) return modal.id

    return this.element.querySelector("[data-fp-modal-slot]")?.getAttribute("data-fp-modal-slot") || ""
  }

  frameElement() {
    if (this.hasFrameTarget) return this.frameTarget

    const modal = document.getElementById(this.modalId())
    return modal?.querySelector("[data-recording-studio-attachable--upload-modal-target='frame']") || null
  }

  resetFrame() {
    const frame = this.frameElement()
    if (!frame) return

    const placeholder = frame.dataset.placeholderHtml || ""
    frame.removeAttribute("src")
    frame.innerHTML = placeholder
  }

  refreshHost() {
    window.Turbo?.cache?.clear?.()

    const frame = this.hostFrame()
    if (frame) {
      this.reloadFrame(frame)
      return
    }

    if (window.Turbo?.visit) {
      window.Turbo.visit(window.location.href, { action: "replace" })
      return
    }

    window.location.reload()
  }

  hostFrame() {
    const frameId = this.refreshFrameValue
    if (!frameId) return null

    const frame = document.getElementById(frameId)
    if (!frame || frame.tagName !== "TURBO-FRAME") return null

    return frame
  }

  reloadFrame(frame) {
    const url = new URL(frame.getAttribute("src") || window.location.href, window.location.href)
    url.searchParams.set("attachable_refresh", String(Date.now()))
    frame.removeAttribute("src")
    frame.setAttribute("src", `${url.pathname}${url.search}${url.hash}`)
  }
}
