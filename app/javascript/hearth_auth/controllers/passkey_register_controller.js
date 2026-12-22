import { Controller } from "@hotwired/stimulus"
import {
  passkeysSupported, createPasskey, postJSON, friendlyError,
  signalUnknownCredential, signalAllAcceptedCredentials, signalCurrentUserDetails
} from "../webauthn"

// "Add a passkey" on the account page.
//
// The page also keeps the person's password manager in step with the
// account (the Signal API, where the browser has it): which passkeys the
// account still has, so a removed one stops being offered, and the current
// email and name. The server renders those as values; they're sent each
// time the page shows, which covers a passkey just removed, an email just
// changed and a reset of sign-in security. A passkey the server refuses as
// it's added is forgotten straight away.
//
// Turbo can morph a fresh page into the one on screen (Hearth apps do, after
// showing a cached preview). That keeps this element, so connect() doesn't
// run again, but puts back the server's `hidden` attributes: so what connect
// shows or hides is applied again after every render.
export default class extends Controller {
  static targets = ["button", "error", "unsupported"]
  static values = {
    optionsUrl: String, createUrl: String,
    rpId: String, userId: String, credentialIds: Array, userName: String, displayName: String
  }

  connect() {
    this.onRender = () => this.refresh()
    document.addEventListener("turbo:render", this.onRender)
    this.refresh()
  }

  disconnect() {
    document.removeEventListener("turbo:render", this.onRender)
  }

  refresh() {
    this.show()
    this.sync()
  }

  show() {
    const supported = passkeysSupported()
    this.buttonTarget.hidden = !supported
    if (this.hasUnsupportedTarget) this.unsupportedTarget.hidden = supported
  }

  // Only for an account that has had a passkey (it has a user handle then).
  async sync() {
    if (!passkeysSupported() || !this.userIdValue) return
    await signalAllAcceptedCredentials(this.rpIdValue, this.userIdValue, this.credentialIdsValue)
    await signalCurrentUserDetails(this.rpIdValue, this.userIdValue, this.userNameValue, this.displayNameValue)
  }

  async add() {
    this.showError(null)
    this.buttonTarget.disabled = true
    let options, credential
    try {
      options = await postJSON(this.optionsUrlValue)
      credential = await createPasskey(options)
    } catch (error) {
      this.buttonTarget.disabled = false
      this.showError(friendlyError(error))
      return
    }

    try {
      const result = await postJSON(this.createUrlValue, { credential })
      window.location.assign(result.redirect)
    } catch (error) {
      // The device made it, but the account doesn't have it: so it shouldn't be offered.
      await signalUnknownCredential(options.rp?.id, credential.id)
      this.buttonTarget.disabled = false
      this.showError(friendlyError(error))
    }
  }

  showError(message) {
    this.errorTarget.textContent = message || ""
    this.errorTarget.hidden = !message
  }
}
