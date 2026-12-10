import { Controller } from "@hotwired/stimulus"
import { passkeysSupported, conditionalMediationAvailable, getPasskey, postJSON, friendlyError } from "../webauthn"

// Passkey sign-in. The button starts the ceremony (and works with phones
// via QR code). Where a page has an email field marked
// autocomplete="username webauthn", data-passkey-login-autofill-value="true"
// also offers saved passkeys in that field's autofill.
//
// Without passkey support (an old browser, or plain http on anything but
// localhost) the button stays hidden, and so does the option.
export default class extends Controller {
  static targets = ["button", "error"]
  static values = { optionsUrl: String, createUrl: String, autofill: Boolean }

  async connect() {
    if (!passkeysSupported()) return

    this.buttonTarget.hidden = false
    if (this.autofillValue && await conditionalMediationAvailable()) this.start(true)
  }

  disconnect() {
    this.controller?.abort()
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
