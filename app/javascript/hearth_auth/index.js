// The browser half of Hearth Auth: three Stimulus controllers and the
// WebAuthn helpers they share. In your app's controllers/index.js:
//
//   import { registerHearthAuth } from "hearth_auth"
//   registerHearthAuth(application)
//
// See README.md for pointing esbuild at the gem.

import PasskeyLoginController from "./controllers/passkey_login_controller"
import PasskeyRegisterController from "./controllers/passkey_register_controller"
import PasskeySignupController from "./controllers/passkey_signup_controller"

export { PasskeyLoginController, PasskeyRegisterController, PasskeySignupController }
export * from "./webauthn"

export function registerHearthAuth(application) {
  application.register("passkey-login", PasskeyLoginController)
  application.register("passkey-register", PasskeyRegisterController)
  application.register("passkey-signup", PasskeySignupController)
}
