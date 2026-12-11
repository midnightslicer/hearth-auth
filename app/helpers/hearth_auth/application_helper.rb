module HearthAuth
  module ApplicationHelper
    # The app's `icon_label` (Hearth's IconsHelper) when it has one, so
    # buttons get their icon; plain text otherwise.
    def hearth_auth_icon_label(name, text)
      respond_to?(:icon_label) ? icon_label(name, text) : text
    end

    # How passkeys unlock on this device, as a line of small text: the general
    # hint from the server, swapped by the passkey-hint controller for the
    # device's own ("Use Face ID or Touch ID" on an iPhone). Words are the
    # hearth_auth.passkey_hints locale keys.
    def hearth_auth_passkey_hint(tag = :small, **options)
      texts = I18n.t("hearth_auth.passkey_hints")
      content_tag(tag, texts[:other], **options.except(:class, :data),
                  class: [ "passkey-device-hint", options[:class] ].compact,
                  data: { controller: "passkey-hint", passkey_hint_texts_value: texts.to_json })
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
