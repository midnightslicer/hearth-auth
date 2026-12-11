require "devise"
require "hearth_auth/version"
require "hearth_auth/configuration"
require "hearth_auth/totp"
require "hearth_auth/qr_code"
require "hearth_auth/web_authn"
require "hearth_auth/web_authn/cbor"
require "hearth_auth/web_authn/cose_key"
require "hearth_auth/web_authn/relying_party"
require "hearth_auth/setup_code"
require "hearth_auth/routes"
require "hearth_auth/engine"

# Sign-in for Hearth apps: passwords (Devise), passkeys, emailed sign-in
# links and codes, two-step verification with recovery codes, first-run
# setup, invitation links and passkey-or-password sign-up. See README.md
# for installing it into an app.
module HearthAuth
  class << self
    def config
      @config ||= Configuration.new
    end

    def configure
      yield config
    end

    # The app's name as people see it: the passkey's site name, the
    # authenticator app's label, email subjects.
    def app_name
      config.app_name.respond_to?(:call) ? config.app_name.call : config.app_name
    end

    # Whether the app can send email right now. Pages say what to do instead
    # when it can't (ask an admin for a link), and invitations aren't emailed.
    def email_enabled?
      config.email_enabled.respond_to?(:call) ? config.email_enabled.call : config.email_enabled
    end

    # Whether the sign-in page offers an emailed link and code.
    def email_sign_in_enabled?
      enabled = config.email_sign_in.respond_to?(:call) ? config.email_sign_in.call : config.email_sign_in
      enabled && email_enabled? ? true : false
    end

    # Signs email-change links (User#email_change_token).
    def email_change_verifier
      Rails.application.message_verifier("hearth_auth/email_change")
    end

    # Host and protocol for links in emails (invitations), so they never
    # come from a request's Host header.
    def url_options
      options = config.url_options.respond_to?(:call) ? config.url_options.call : config.url_options
      options || {}
    end
  end
end
