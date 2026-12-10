module HearthAuth
  # A single-use link that signs someone in without a password or passkey.
  #
  # Emailed ones ("Email me a sign-in link") also carry a six-digit code, for
  # when the email is read on a different device from the one signing in.
  # An admin can also make one to hand over by text or in person.
  #
  # Only HMAC digests of the token and code are stored. Signing in with any
  # link or code deletes all of that person's links.
  class SignInLink < ActiveRecord::Base
    self.table_name = "sign_in_links"

    # Wrong guesses before a code stops working (the link itself still works).
    CODE_ATTEMPTS = 5
    # Emailed links that can be live at once, so the form can't flood an inbox.
    LIVE_EMAILED_LIMIT = 3

    belongs_to :user, class_name: "::User"

    scope :live, -> { where("expires_at > ?", Time.current) }
    scope :emailed, -> { where.not(code_digest: nil) }

    # The raw token and code, only known on the object that made them.
    attr_reader :token, :code

    class << self
      # Makes a link for the user. Returns it, with `token` (and `code`,
      # if `with_code`) readable for putting in the email or URL.
      def issue!(user, expires_in:, with_code: false)
        where(user: user).where("expires_at <= ?", Time.current).delete_all
        link = new(user: user, expires_at: expires_in.from_now)
        link.send(:generate, with_code: with_code)
        link.save!
        link
      end

      # Whether another emailed link may be sent to this user right now.
      def can_email?(user)
        live.emailed.where(user: user).count < LIVE_EMAILED_LIMIT
      end

      def find_by_token(raw)
        return if raw.blank?

        live.find_by(token_digest: digest("token", raw.to_s))
      end

      def digest(kind, value)
        OpenSSL::HMAC.hexdigest("SHA256", Rails.application.secret_key_base, "sign-in-link:#{kind}:#{value}")
      end

      # People type codes with spaces or dashes ("123 456"); only digits count.
      def normalize_code(code)
        code.to_s.gsub(/\D/, "")
      end
    end

    def expired?
      expires_at <= Time.current
    end

    # Uses the link up. False if it was already used, by another request too.
    def claim!
      return false unless self.class.live.where(id: id).delete_all == 1

      self.class.where(user_id: user_id).delete_all
      true
    end

    # Checks a typed code and, if it matches, uses the link up. Each try
    # counts, so a code can only be guessed CODE_ATTEMPTS times.
    def claim_with_code!(code)
      return false if code_digest.blank? || expired?

      counted = self.class.where(id: id).where(code_attempts: ...CODE_ATTEMPTS)
                    .update_all("code_attempts = code_attempts + 1") == 1
      return false unless counted

      typed = self.class.digest("code", self.class.normalize_code(code))
      ActiveSupport::SecurityUtils.secure_compare(code_digest, typed) && claim!
    end

    private

    def generate(with_code:)
      @token = SecureRandom.urlsafe_base64(32)
      self.token_digest = self.class.digest("token", @token)
      return unless with_code

      @code = format("%06d", SecureRandom.random_number(1_000_000))
      self.code_digest = self.class.digest("code", @code)
    end
  end
end
