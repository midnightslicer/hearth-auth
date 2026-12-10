module HearthAuth
  # A fresh server is open to whoever reaches it first, so until the first
  # account exists, /setup asks for a code printed in the server's log at
  # boot (and by `bin/rails setup:code`).
  #
  # The code is four groups of four from an HMAC of the secret key base:
  # stable across restarts, different on every install, and useless once
  # setup is done.
  module SetupCode
    module_function

    def code
      digest = OpenSSL::HMAC.digest("SHA256", Rails.application.secret_key_base, "#{app_key} setup code")
      Totp.base32_encode(digest)[0, 16].downcase.scan(/.{4}/).join("-")
    end

    def required?
      setting = HearthAuth.config.setup_code_required
      setting.respond_to?(:call) ? setting.call : setting
    end

    # Spaces, dashes and capitals don't matter.
    def valid?(typed)
      normalized = typed.to_s.downcase.gsub(/[^a-z2-7]/, "")
      ActiveSupport::SecurityUtils.secure_compare(normalized, code.delete("-"))
    end

    # Whether the server still needs setting up: no accounts yet.
    def pending?
      !::User.exists?
    end

    # "Wherewithal" for module Wherewithal, "Wishlists" for WishlistsApp.
    def server_name
      app_key.titleize
    end

    # Part of the HMAC message, so each app's code differs on a shared key.
    def app_key
      Rails.application.class.module_parent_name.underscore.delete_suffix("_app")
    end

    # Printed to the server's output at boot while setup is pending, where
    # the person who started the server will look.
    def banner
      <<~BANNER

        ================================================================
          #{server_name} is ready to set up.
          Open /setup in your browser and enter this setup code:

              #{code}

          Print it again any time with: bin/rails setup:code
        ================================================================

      BANNER
    end
  end
end
