import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = {
    src: String,
    modalId: String
  }

  connect() {
    this.onTriggerClick = this.onTriggerClick.bind(this)
    document.addEventListener("click", this.onTriggerClick, true)
    if (this.modalAlreadyOpen()) this.load()
  }

  disconnect() {
    document.removeEventListener("click", this.onTriggerClick, true)
  }

  onTriggerClick(event) {
    const trigger = event.target.closest("[data-modal-id]")
    if (!trigger || trigger.dataset.modalId !== this.modalIdValue) return

    this.load()
  }

  load() {
    if (!this.hasSrcValue || this.element.getAttribute("src")) return

    this.element.setAttribute("src", this.srcValue)
  }

  modalAlreadyOpen() {
    if (!this.hasModalIdValue) return false

    const modal = document.getElementById(this.modalIdValue)
    return Boolean(modal && !modal.classList.contains("hidden"))
  }
}
