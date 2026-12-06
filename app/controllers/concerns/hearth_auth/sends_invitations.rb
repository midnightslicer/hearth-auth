module HearthAuth
  # Making and re-sending invitation links, for any controller that does it
  # (an organizer's own page, an admin page...). Needs an `invitation_url`
  # route taking the raw token: `get "invitations/:token" => ..., as: :invitation`.
  #
  # The join link holds the raw token, which is only known at the moment
  # it's made, so it's handed to the next page once, in flash[:invite_link],
  # for copying.
  module SendsInvitations
    extend ActiveSupport::Concern

    private

    # Saves the invitation and emails it where it can. Returns whether it saved.
    def issue_invitation(invitation)
      return false unless invitation.save

      deliver_invitation(invitation, invitation.raw_token)
      true
    end

    # A fresh link for a pending invitation; the old one stops working.
    def reissue_invitation(invitation)
      deliver_invitation(invitation, invitation.rotate_token!, resent: true)
    end

    def deliver_invitation(invitation, raw_token, resent: false)
      join_url = join_link(raw_token)
      emailed = invitation.email.present? && HearthAuth.email_enabled?
      HearthAuth::InvitationMailer.invite(invitation, join_url).deliver_later if emailed
      flash[:invite_link] = join_url
      key = "#{resent ? 'resent' : 'made'}_#{emailed ? 'emailed' : 'link'}"
      flash[:notice] = I18n.t("hearth_auth.invitations.#{key}", email: invitation.email)
    end

    # The app's public address rather than the request's Host header, which
    # a client controls.
    def join_link(raw_token)
      invitation_url(raw_token, **HearthAuth.url_options)
    end
  end
end
