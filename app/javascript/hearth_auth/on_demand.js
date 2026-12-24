// The passkey controllers, loaded only by pages that have one: sign-in,
// sign-up and the account page. Everywhere else the app carries this file and
// not the WebAuthn code. In your app's controllers/index.js, instead of
// registerHearthAuth:
//
//   import { registerHearthAuthOnDemand } from "hearth_auth/on_demand"
//   registerHearthAuthOnDemand(application)
//
// Needs esbuild's --splitting; without it this works, and saves nothing. See
// README.md.

import { Controller } from "@hotwired/stimulus"

const IDENTIFIERS = ["passkey-login", "passkey-register", "passkey-signup", "passkey-hint"]

export function registerHearthAuthOnDemand(application) {
  let loading
  // Registering the real controllers takes the place of these stand-ins, and
  // connects them to what's already on the page.
  const load = () => {
    loading ||= import("./index").then(
      ({ registerHearthAuth }) => registerHearthAuth(application),
      (error) => {
        loading = null // offline, say: the next page with one tries again
        console.warn("Hearth Auth: the passkey controllers didn't load", error)
      }
    )
  }

  class StandIn extends Controller {
    connect() { load() }
    // A way to sign in picked on a sign-up form in the meantime: the real
    // controller keeps it instead of picking the passkey. (The passkey
    // buttons are hidden until it shows them, so they can't be pressed yet.)
    choose() {
      const choice = this.element.querySelector("[data-passkey-signup-target~=choice]")
      if (choice) choice.dataset.chosen = "true"
    }
  }
  for (const identifier of IDENTIFIERS) application.register(identifier, StandIn)
}
