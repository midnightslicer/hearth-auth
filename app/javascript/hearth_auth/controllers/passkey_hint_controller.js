import { Controller } from "@hotwired/stimulus"
import { passkeyHintKey } from "../webauthn"

// How passkeys unlock on this device ("Use Face ID or Touch ID" on an
// iPhone), under the word "passkey" wherever it's offered. The server
// renders the general hint and every device's version (hearth_auth_passkey_hint);
// this picks the one that fits. Applied again after each Turbo render, as a
// morph puts the server's text back without reconnecting.
export default class extends Controller {
  static values = { texts: Object }

  connect() {
    this.onRender = () => this.apply()
    document.addEventListener("turbo:render", this.onRender)
    this.apply()
  }

  disconnect() {
    document.removeEventListener("turbo:render", this.onRender)
  }

  async apply() {
    const key = await passkeyHintKey()
    // No passkeys here at all: the passkey option is hidden too.
    this.element.hidden = !key
    const text = key && this.textsValue[key]
    if (text) this.element.textContent = text
  }
}
