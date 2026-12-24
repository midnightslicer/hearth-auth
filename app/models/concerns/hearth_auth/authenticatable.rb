module HearthAuth
  # Everything sign-in needs on your User model:
  #
  #   class User < ApplicationRecord
  #     include HearthAuth::Authenticatable
  #   end
  #
  # It calls Devise for you (database_authenticatable, recoverable,
  # rememberable, validatable; no registerable: accounts come only from setup
  # and invitations) and adds passkeys, sign-in links, two-step verification
  # with recovery codes, and "sign out everywhere". Columns: see the install
  # migration.
  module Authenticatable
    extend ActiveSupport::Concern

    included do
      devise :database_authenticatable, :recoverable, :rememberable, :validatable
      # After Devise's modules, so these can call `super` into them.
      include Overrides

      encrypts :otp_secret
      serialize :otp_recovery_codes, coder: JSON

      has_many :passkeys, dependent: :destroy
      has_many :sign_in_links, class_name: "HearthAuth::SignInLink", dependent: :delete_all

      # Set when an account is created with a passkey, or to sign in with
      # emailed links only, instead of a password.
      attr_accessor :signing_up_with_passkey, :signing_up_with_email

      # A new password also stops every "remember me" cookie (Devise's
      # remember_token outlives it otherwise); sessions end with the salt.
      after_update :forget_remembered_devices, if: :saved_change_to_encrypted_password?
      # Links already emailed went to the old address.
      after_update -> { sign_in_links.delete_all }, if: :saved_change_to_email?
    end

    def password_set?
      encrypted_password.present?
    end

    # Ways left to sign in; used to stop someone removing their last one.
    # Emailed sign-in links count while the app offers them.
    def sign_in_methods_count
      (password_set? ? 1 : 0) + passkeys.count + (HearthAuth.email_sign_in_enabled? ? 1 : 0)
    end

    def webauthn_handle
      self.webauthn_id ||= WebAuthn::Base64Url.encode(SecureRandom.random_bytes(32))
      WebAuthn::Base64Url.decode(webauthn_id)
    end

    # ---- Two-step verification (TOTP) ----

    def two_factor_enabled?
      otp_enabled_at.present? && otp_secret.present?
    end

    # Turns it on once the person proves their app produces the right code.
    # Returns the plain recovery codes (shown once), or nil if the code is wrong.
    def enable_two_factor!(secret, code)
      step = Totp.verify(secret, code) or return nil

      codes = new_recovery_codes
      update!(otp_secret: secret, otp_enabled_at: Time.current, otp_last_used_step: step,
              otp_recovery_codes: codes.map { |c| recovery_digest(c) })
      codes
    end

    def disable_two_factor!
      update!(otp_secret: nil, otp_enabled_at: nil, otp_last_used_step: nil, otp_recovery_codes: nil)
    end

    # Accepts a current authenticator code or an unused recovery code.
    def verify_second_factor!(code)
      return false unless two_factor_enabled?

      verify_otp!(code) || consume_recovery_code!(code)
    end

    def recovery_codes_remaining
      Array(otp_recovery_codes).size
    end

    def regenerate_recovery_codes!
      codes = new_recovery_codes
      update!(otp_recovery_codes: codes.map { |c| recovery_digest(c) })
      codes
    end

    # Lets an admin help someone who lost their phone: clears two-step and
    # passkeys so they can get back in with a password reset, and signs them
    # out everywhere, the lost phone included.
    def reset_sign_in_security!
      transaction do
        passkeys.destroy_all
        disable_two_factor!
        sign_out_everywhere!
      end
    end

    # Every session, "remember me" cookie and unused sign-in link stops working.
    def sign_out_everywhere!
      sign_in_links.delete_all
      update_columns(session_token: SecureRandom.hex(16), remember_token: nil, remember_created_at: nil)
    end

    # A password reset link an admin can pass on by hand, for servers without
    # email (or for someone whose email isn't arriving). Same token and
    # expiry as the emailed link.
    def generate_password_reset_token!
      set_reset_password_token
    end

    # A single-use sign-in link an admin can pass on by hand (a text, a note),
    # for someone who can't manage a password or passkey and can't get email
    # here. Returns the raw token, for `user_sign_in_link_url(token: token)`.
    # Two-step verification, if on, is still asked for.
    def generate_sign_in_link_token!(expires_in: HearthAuth.config.handed_sign_in_link_ttl)
      HearthAuth::SignInLink.issue!(self, expires_in: expires_in).token
    end

    # A link for the new address to confirm an email change. Signed, not
    # stored: it carries the account, the new address and what must still be
    # true when it's opened (the same old address, password and sessions), so
    # changing email again, a new password or "sign out everywhere" makes it
    # stop working.
    def email_change_token(new_email)
      HearthAuth.email_change_verifier.generate(
        [ id, new_email, email, session_digest ],
        purpose: :email_change, expires_in: HearthAuth.config.email_change_ttl
      )
    end

    # Stands for what keeps this account's sessions going (its password and
    # session_token), without giving any of it away.
    def session_digest
      OpenSSL::HMAC.hexdigest("SHA256", Rails.application.secret_key_base, "session:#{authenticatable_salt}")
    end

    # Changes the email now (the old address is told, if email works).
    # Unused sign-in links stop working: they went to the old address.
    def change_email_to!(new_email)
      old_email = email
      update!(email: new_email)
      send_devise_notification(:email_changed, to: old_email) if HearthAuth.email_enabled?
      true
    end

    class_methods do
      # [user, new_email] for a valid email-change link, else nil.
      def find_by_email_change_token(token)
        id, new_email, old_email, session = HearthAuth.email_change_verifier.verified(token.to_s, purpose: :email_change)
        user = find_by(id: id) if id
        return unless user && user.email == old_email && user.session_digest == session

        [ user, new_email ]
      end
    end

    # Overrides of Devise's own methods, included after Devise's modules.
    module Overrides
      # Devise keeps this in each session and checks it on every request.
      # It's the password hash's salt, which a passkey-only account doesn't
      # have, so session_token is added: changing either ends every session.
      def authenticatable_salt
        "#{super}#{session_token}"
      end

      # An account without a password takes as long to say no as one with, so
      # the sign-in form doesn't tell which addresses have an account.
      def valid_password?(password)
        return super if password_set?

        Devise::Encryptor.digest(self.class, password.to_s)
        false
      end

      protected

      # Devise mail goes through the job queue: a slow or unconfigured SMTP
      # server shouldn't turn "forgot password" into an error page.
      def send_devise_notification(notification, *args)
        devise_mailer.send(notification, self, *args).deliver_later
      end

      # Devise :validatable hook. Passkey and email-only sign-ups have no
      # password to validate.
      def password_required?
        return false if (signing_up_with_passkey || signing_up_with_email) && password.blank?

        super
      end
    end

    private

    def verify_otp!(code)
      step = Totp.verify(otp_secret, code, after: otp_last_used_step) or return false

      # Conditional update so two requests can't both spend the same code.
      self.class.where(id: id).where("otp_last_used_step IS NULL OR otp_last_used_step < ?", step)
          .update_all(otp_last_used_step: step) == 1
    end

    def consume_recovery_code!(code)
      digest = recovery_digest(code)
      # Locked, and read again, so two requests can't both spend the same code.
      with_lock do
        remaining = Array(otp_recovery_codes)
        next false unless remaining.any? { |stored| ActiveSupport::SecurityUtils.secure_compare(stored, digest) }

        update!(otp_recovery_codes: remaining - [ digest ])
      end
    end

    def new_recovery_codes
      Array.new(HearthAuth.config.recovery_code_count) do
        Totp.base32_encode(SecureRandom.random_bytes(7))[0, 10].downcase.insert(5, "-")
      end
    end

    # Same digest as the apps used before the gem, so saved codes still work.
    def recovery_digest(code)
      normalized = code.to_s.downcase.gsub(/[^a-z2-7]/, "")
      OpenSSL::HMAC.hexdigest("SHA256", Rails.application.secret_key_base, "recovery-code:#{normalized}")
    end

    def forget_remembered_devices
      update_columns(remember_token: nil, remember_created_at: nil)
    end
  end
end
