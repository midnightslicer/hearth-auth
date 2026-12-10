module HearthAuth
  # Account creation for your setup wizard and invitation links. People can
  # sign up with a passkey (no password at all), a password, or, where the
  # app sends email, emailed sign-in links only (no password or passkey).
  # The form's `sign_in_with` says which; #attach_signup_credentials reads it.
  #
  # The passkey path is two requests: an options action validates the
  # profile fields first (so a typo doesn't leave an orphaned passkey on the
  # device) and returns registration options; the browser creates the
  # passkey and the form is submitted with the credential in
  # `passkey_credential`, which #attach_signup_passkey verifies before the
  # account is saved.
  #
  #   class InvitationsController < ApplicationController
  #     include HearthAuth::Signup
  #
  #     def passkey_options
  #       render_signup_passkey_options(build_user)
  #     end
  #
  #     def join
  #       @user = build_user
  #       if attach_signup_credentials(@user) && @user.save ...
  #     end
  #   end
  module Signup
    extend ActiveSupport::Concern
    include PasskeyCeremony

    included do
      helper_method :email_only_signup?
    end

    private

    # Whether the form offers "Email me a link each time": only while the app
    # can send email, and only where #offer_email_only_signup? says so.
    def email_only_signup?
      HearthAuth.email_sign_in_enabled? && offer_email_only_signup?
    end

    # Hook: false to never offer an email-only account on this form.
    def offer_email_only_signup?
      true
    end

    # How the new account will sign in: emailed links only (`sign_in_with`
    # is "email"), a passkey (a `passkey_credential` was sent) or a password.
    # Returns false, with an error on the user, if a passkey doesn't verify.
    def attach_signup_credentials(user)
      if params[:sign_in_with] == "email" && email_only_signup?
        user.signing_up_with_email = true
        user.password = nil
        user.encrypted_password = "" # Devise keeps the digest of a password the form sent
        true
      else
        attach_signup_passkey(user)
      end
    end

    def render_signup_passkey_options(user)
      user.signing_up_with_passkey = true
      return render_json_error(user.errors.full_messages.to_sentence) unless user.valid?

      handle = SecureRandom.random_bytes(32)
      challenge = start_ceremony(:passkey_signup, handle: WebAuthn::Base64Url.encode(handle))
      render json: relying_party.registration_options(
        challenge: challenge, user_handle: handle, user_name: user.email, display_name: hearth_auth_display_name(user)
      )
    end

    # Returns false (with an error on the user) if a passkey was sent but
    # doesn't verify. Without one, the account needs a password as usual.
    def attach_signup_passkey(user)
      return true if params[:passkey_credential].blank?

      state = finish_ceremony(:passkey_signup)
      registration = relying_party.verify_registration(credential_param(:passkey_credential), challenge: state["challenge"])
      user.signing_up_with_passkey = true
      user.webauthn_id = state["handle"]
      user.passkeys.build(Passkey.attributes_from(registration, name: Passkey.name_from_user_agent(request.user_agent)))
      true
    rescue WebAuthn::Error => error
      Rails.logger.info("Sign-up passkey refused: #{error.message}")
      user.errors.add(:base, I18n.t("hearth_auth.signup.passkey_failed"))
      false
    end

    def hearth_auth_display_name(user)
      user.try(:full_name).presence || user.try(:display_name).presence || user.email
    end

    # The sign-up form's fields: email, password and config.signup_fields.
    def signup_params
      params.require(:user).permit(:email, :password, *HearthAuth.config.signup_fields)
    end
  end
end
