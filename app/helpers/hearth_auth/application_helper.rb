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

    # The RP ID passkeys here belong to, for pages that tell the browser
    # about them (the Signal API): always the server's, never the page's guess.
    def hearth_auth_passkey_rp_id
      HearthAuth::WebAuthn.rp_id(request)
    end

    # On a sign-up form shown again after a passkey was sent: that passkey's
    # id, as the server refused it. Nil otherwise, or if it isn't a credential
    # id at all.
    def hearth_auth_signup_orphan_passkey_id
      value = params[:passkey_credential]
      credential =
        if value.is_a?(String) && value.present? then JSON.parse(value)
        elsif value.respond_to?(:to_unsafe_h) then value.to_unsafe_h
        end
      id = credential["id"] if credential.is_a?(Hash)
      id if id.is_a?(String) && id.match?(/\A[A-Za-z0-9_-]+\z/) && id.length % 4 != 1
    rescue JSON::ParserError
      nil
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
