import { Controller } from "@hotwired/stimulus"
import {
  passkeysSupported, conditionalMediationAvailable, getPasskey, postJSON, friendlyError, signalUnknownCredential
} from "../webauthn"

// Passkey sign-in. The button starts the ceremony (and works with phones
// via QR code). Where a page has an email field marked
// autocomplete="username webauthn", data-passkey-login-autofill-value="true"
// also offers saved passkeys in that field's autofill; a page can have the
// autofill without the button.
//
// A passkey the server doesn't know (it was removed from the account) comes
// back as a 404, and the browser is told to forget it (the Signal API).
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

  connect() {
    this.onRender = () => this.show()
    document.addEventListener("turbo:render", this.onRender)
    this.show()
    this.offerAutofill()
  }

  disconnect() {
    document.removeEventListener("turbo:render", this.onRender)
    this.controller?.abort()
  }

  show() {
    if (passkeysSupported() && this.hasButtonTarget) this.buttonTarget.hidden = false
  }

  async offerAutofill() {
    if (this.autofillValue && await conditionalMediationAvailable()) this.start(true)
  }

  signIn() {
    this.start(false)
  }

  // An explicit request aborts a pending autofill one first: a browser runs
  // one passkey request at a time.
  async start(conditional) {
    this.controller?.abort()
    const controller = (this.controller = new AbortController())
    this.showError(null)
    let options, credential
    try {
      options = await postJSON(this.optionsUrlValue)
      credential = await getPasskey(options, { conditional, signal: controller.signal })
    } catch (error) {
      if (controller.signal.aborted) return
      // Dismissing the prompt isn't an error worth showing, and leaves the
      // passkeys in the email field's autofill.
      if (error?.name === "NotAllowedError") {
        if (!conditional) this.offerAutofill()
        return
      }
      this.showError(friendlyError(error))
      return
    }

    try {
      const result = await postJSON(this.createUrlValue, { credential })
      window.location.assign(result.redirect)
    } catch (error) {
      if (error.status === 404) await signalUnknownCredential(options.rpId, credential.id)
      this.showError(friendlyError(error))
      this.offerAutofill()
    }
  }

  showError(message) {
    if (!this.hasErrorTarget) return
    this.errorTarget.textContent = message || ""
    this.errorTarget.hidden = !message
  }
}
