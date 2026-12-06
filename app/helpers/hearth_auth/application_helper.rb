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
  end
end
