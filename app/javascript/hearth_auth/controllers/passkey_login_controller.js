import { Controller } from "@hotwired/stimulus"
import { passkeysSupported, conditionalMediationAvailable, getPasskey, postJSON, friendlyError } from "../webauthn"

// Passkey sign-in. The button starts the ceremony (and works with phones
// via QR code). Where a page has an email field marked
// autocomplete="username webauthn", data-passkey-login-autofill-value="true"
// also offers saved passkeys in that field's autofill.
//
// Without passkey support (an old browser, or plain http on anything but
// localhost) the button stays hidden, and so does the option.
// Turbo can morph a fresh page into the one on screen (Hearth apps do, after
// showing a cached preview). That keeps this element, so connect() doesn't
// run again, but puts back the server's `hidden` attributes: so what connect
// shows or hides is applied again after every render.
export default class extends Controller {
  static targets = ["button", "error"]
  static values = { optionsUrl: String, createUrl: String, autofill: Boolean }

  async connect() {
    this.onRender = () => this.show()
    document.addEventListener("turbo:render", this.onRender)
    this.show()
    if (passkeysSupported() && this.autofillValue && await conditionalMediationAvailable()) this.start(true)
  }

  disconnect() {
    document.removeEventListener("turbo:render", this.onRender)
    this.controller?.abort()
  }

  show() {
    if (passkeysSupported()) this.buttonTarget.hidden = false
  }

  signIn() {
    this.start(false)
  }

  async start(conditional) {
    this.controller?.abort()
    const controller = (this.controller = new AbortController())
    this.showError(null)
    try {
      const options = await postJSON(this.optionsUrlValue)
      const credential = await getPasskey(options, { conditional, signal: controller.signal })
      const result = await postJSON(this.createUrlValue, { credential })
      window.location.assign(result.redirect)
    } catch (error) {
      if (controller.signal.aborted) return
      // Dismissing the autofill prompt isn't an error worth showing.
      if (conditional && error?.name === "NotAllowedError") return
      this.showError(friendlyError(error))
    }
  }

  showError(message) {
    this.errorTarget.textContent = message || ""
    this.errorTarget.hidden = !message
  }
}
