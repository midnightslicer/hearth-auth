module HearthAuth
  # The invitation email. Every part of it can be changed from the app:
  #
  # - the words, in config/locales (hearth_auth.invitation_mailer.*);
  # - what the app is for and anything else to say, in
  #   app/views/hearth_auth/invitation_mailer/_details.{html,text}.erb;
  # - the whole thing, in app/views/hearth_auth/invitation_mailer/invite.*.
  class InvitationMailer < HearthAuth.config.parent_mailer.constantize
    helper HearthAuth::ApplicationHelper

    def invite(invitation, join_url)
      @invitation = invitation
      @join_url = join_url
      @group = invitation.group
      @group_name = @group.try(:name)
      @inviter = invitation.invited_by
      @inviter_name = @inviter.try(:display_name).presence || I18n.t("hearth_auth.invitation_mailer.someone")
      @note = invitation.note if invitation.respond_to?(:note)
      @app_name = HearthAuth.app_name
      @expires_in = HearthAuth.config.invitation_ttl.inspect

      mail(to: invitation.email, subject: I18n.t("hearth_auth.invitation_mailer.subject", group: @group_name, app: @app_name))
    end
  end
end
