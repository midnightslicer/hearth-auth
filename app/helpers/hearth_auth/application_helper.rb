module HearthAuth
  module ApplicationHelper
    # The app's `icon_label` (Hearth's IconsHelper) when it has one, so
    # buttons get their icon; plain text otherwise.
    def hearth_auth_icon_label(name, text)
      respond_to?(:icon_label) ? icon_label(name, text) : text
    end

    def hearth_auth_app_name
      HearthAuth.app_name
    end

    # How a person is named on invitation pages: full name, display name or email.
    def hearth_auth_person_name(user)
      return if user.nil?

      user.try(:full_name).presence || user.try(:display_name).presence || user.email
    end

    # What an invitation joins (its group's name), or the app itself for an
    # invitation without a group.
    def hearth_auth_invitation_group_name(invitation)
      invitation.try(:group)&.name.presence || hearth_auth_app_name
    end
  end
end
