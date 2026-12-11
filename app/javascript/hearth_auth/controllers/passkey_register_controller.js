import { Controller } from "@hotwired/stimulus"
import { passkeysSupported, createPasskey, postJSON, friendlyError } from "../webauthn"

// "Add a passkey" on the account page.
// Turbo can morph a fresh page into the one on screen (Hearth apps do, after
// showing a cached preview). That keeps this element, so connect() doesn't
// run again, but puts back the server's `hidden` attributes: so what connect
// shows or hides is applied again after every render.
export default class extends Controller {
  static targets = ["button", "error", "unsupported"]
  static values = { optionsUrl: String, createUrl: String }

  connect() {
    this.onRender = () => this.show()
    document.addEventListener("turbo:render", this.onRender)
    this.show()
  }

  disconnect() {
    document.removeEventListener("turbo:render", this.onRender)
  }

  show() {
    const supported = passkeysSupported()
    this.buttonTarget.hidden = !supported
    if (this.hasUnsupportedTarget) this.unsupportedTarget.hidden = supported
  }

  async add() {
    this.showError(null)
    this.buttonTarget.disabled = true
    try {
      const options = await postJSON(this.optionsUrlValue)
      const credential = await createPasskey(options)
      const result = await postJSON(this.createUrlValue, { credential })
      window.location.assign(result.redirect)
    } catch (error) {
      this.buttonTarget.disabled = false
      this.showError(friendlyError(error))
    }
  }

  showError(message) {
    this.errorTarget.textContent = message || ""
    this.errorTarget.hidden = !message
  }
}
