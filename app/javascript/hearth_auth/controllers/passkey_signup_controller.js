import { Controller } from "@hotwired/stimulus"
import { passkeysSupported, createPasskey, postJSON, friendlyError, signalUnknownCredential } from "../webauthn"

// Sign-up forms (setup wizard, invitation links). The form asks how the new
// account will sign in: a passkey (the default where passkeys work), a link
// emailed each time (where the server offers it) or a password. For a
// passkey, submitting first asks the server to check the profile fields and
// hand back registration options, then the browser creates the passkey and
// the form is submitted with it attached. If the server then refuses it,
// the form comes back with an `orphan` target naming that passkey, and the
// browser is told to forget it (the Signal API), as no account has it.
// Turbo can morph a fresh page into the one on screen (Hearth apps do, after
// showing a cached preview). That keeps this element, so connect() doesn't
// run again, but puts back the server's `hidden` attributes: so what connect
// shows or hides is applied again after every render.
export default class extends Controller {
  static targets = ["choice", "passkeyOption", "passwordSection", "password", "passkeySection", "emailSection",
                    "credential", "error", "submit", "orphan"]
  static values = { optionsUrl: String }

  connect() {
    this.onSubmit = this.submit.bind(this)
    this.element.addEventListener("submit", this.onSubmit)
    this.onRender = () => this.setUp()
    document.addEventListener("turbo:render", this.onRender)
    this.setUp()
    this.forgetOrphan()
  }

  disconnect() {
    this.element.removeEventListener("submit", this.onSubmit)
    document.removeEventListener("turbo:render", this.onRender)
  }

  // The choices on offer, and the default one: what the server's HTML can't know.
  setUp() {
    const passkeys = passkeysSupported()
    if (this.hasPasskeyOptionTarget) this.passkeyOptionTarget.hidden = !passkeys
    // After a failed submit the server keeps the choice; otherwise a passkey.
    const chosen = this.hasChoiceTarget && this.choiceTarget.dataset.chosen === "true"
    if (passkeys && !chosen) this.select("passkey")
    if (this.hasChoiceTarget) {
      const shown = this.choiceTarget.querySelectorAll("label:not([hidden])").length
      this.choiceTarget.hidden = shown < 2
    }
    this.render()
  }

  forgetOrphan() {
    if (!this.hasOrphanTarget) return
    const { rpId, credentialId } = this.orphanTarget.dataset
    signalUnknownCredential(rpId, credentialId)
  }

  get mode() {
    const checked = this.element.querySelector('input[name="sign_in_with"]:checked')
    return checked ? checked.value : "password"
  }

  select(value) {
    const radio = this.element.querySelector(`input[name="sign_in_with"][value="${value}"]`)
    if (radio) radio.checked = true
  }

  choose() {
    this.showError(null)
    this.render()
    if (this.mode === "password") this.passwordTarget.focus()
  }

  render() {
    const mode = this.mode
    this.passwordSectionTarget.hidden = mode !== "password"
    this.passwordTarget.required = mode === "password"
    this.passwordTarget.disabled = mode !== "password"
    this.passkeySectionTarget.hidden = mode !== "passkey"
    if (this.hasEmailSectionTarget) this.emailSectionTarget.hidden = mode !== "email"
    const { passkeyLabel, passwordLabel } = this.submitTarget.dataset
    this.submitTarget.value = mode === "passkey" ? passkeyLabel : passwordLabel
  }

  async submit(event) {
    if (this.mode !== "passkey" || this.credentialTarget.value) return

    event.preventDefault()
    if (!this.element.reportValidity()) return

    this.showError(null)
    this.submitTarget.disabled = true
    try {
      const options = await postJSON(this.optionsUrlValue, new FormData(this.element))
      const credential = await createPasskey(options)
      this.credentialTarget.value = JSON.stringify(credential)
      this.submitTarget.disabled = false
      this.element.requestSubmit()
    } catch (error) {
      this.submitTarget.disabled = false
      this.showError(friendlyError(error))
    }
  }

  showError(message) {
    this.errorTarget.textContent = message || ""
    this.errorTarget.hidden = !message
  }
}
