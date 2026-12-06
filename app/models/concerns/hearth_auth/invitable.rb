module HearthAuth
  # A single-use, expiring invitation link into a group (a family's space, a
  # household...). Only a SHA256 digest of the link's token is stored.
  #
  #   class Invitation < ApplicationRecord
  #     include HearthAuth::Invitable
  #     invitation_group :space
  #   end
  #
  # Columns: token (string, unique), email (optional), note, invited_by_id,
  # expires_at, accepted_at, and the group's foreign key.
  module Invitable
    extend ActiveSupport::Concern

    included do
      belongs_to :invited_by, class_name: "User", optional: true

      # Email is optional: without one the invite is a single-use link an
      # organizer can text, and the person types their own email when joining.
      normalizes :email, with: ->(email) { email.strip.downcase.presence }
      validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_nil: true
      validates :token, presence: true, uniqueness: true

      before_validation :generate_token, on: :create
      before_validation :set_expires_at, on: :create

      attr_reader :raw_token
    end

    class_methods do
      # The association the invitation joins people to. `invitation.group`
      # returns it, and emails and pages use its `name`.
      def invitation_group(association)
        belongs_to association unless reflect_on_association(association)
        define_method(:group) { public_send(association) } unless association.to_sym == :group
      end

      # Looks up an invitation by its raw token; only the digest persists.
      def find_by_raw_token(raw)
        find_by(token: Digest::SHA256.hexdigest(raw.to_s))
      end
    end

    def accepted?
      accepted_at.present?
    end

    def pending?
      !accepted? && !expired?
    end

    def expired?
      expires_at < Time.current
    end

    def status
      return "accepted" if accepted?
      return "expired" if expired?

      "pending"
    end

    # Marks the invitation accepted; refused if already used or expired. The
    # conditional update means two simultaneous joins can't both succeed.
    def accept!
      return false if accepted? || expired?

      now = Time.current
      claimed = self.class.where(id: id, accepted_at: nil).where("expires_at > ?", now)
                    .update_all(accepted_at: now, updated_at: now)
      return false unless claimed == 1

      self.accepted_at = now
      true
    end

    def existing_user
      ::User.find_by(email: email) if email.present?
    end

    def open_link?
      email.blank?
    end

    # Issues a fresh raw token (stored as digest), invalidating the old link.
    def rotate_token!
      @raw_token = SecureRandom.urlsafe_base64(32)
      self.token = Digest::SHA256.hexdigest(@raw_token)
      save!
      @raw_token
    end

    private

    def generate_token
      return if token.present?

      @raw_token = SecureRandom.urlsafe_base64(32)
      self.token = Digest::SHA256.hexdigest(@raw_token)
    end

    def set_expires_at
      self.expires_at ||= HearthAuth.config.invitation_ttl.from_now
    end
  end
end
