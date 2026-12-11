module HearthAuth
  # Devise's account email (password reset, a changed email or password), in
  # Hearth's words. It's the app's own mailer underneath (config.parent_mailer),
  # so it comes from the app's address with the app's mail layout, not
  # Devise's `mailer_sender`. Change the words in config/locales
  # (hearth_auth.devise_mailer.*), or a whole email in
  # app/views/hearth_auth/devise_mailer/.
  class DeviseMailer < HearthAuth.config.parent_mailer.constantize
    include Devise::Mailers::Helpers
    helper HearthAuth::ApplicationHelper

    def reset_password_instructions(record, token, opts = {})
      @token = token
      # The app's public address, never the request's Host header.
      @reset_url = edit_user_password_url(reset_password_token: token, **HearthAuth.url_options)
      @expires_in = Devise.reset_password_within.inspect
      hearth_mail(record, :reset_password_instructions, opts)
    end

    # To the old address, after the email changed (User#change_email_to!).
    def email_changed(record, opts = {})
      hearth_mail(record, :email_changed, opts)
    end

    # Only sent if the app turns on Devise's send_password_change_notification.
    def password_change(record, opts = {})
      hearth_mail(record, :password_change, opts)
    end

    # Not used by Hearth apps (no :confirmable or :lockable), but Devise's
    # mailer has them; they fall back to Devise's own wording and views.
    def confirmation_instructions(record, token, opts = {})
      @token = token
      devise_mail(record, :confirmation_instructions, opts)
    end

    def unlock_instructions(record, token, opts = {})
      @token = token
      devise_mail(record, :unlock_instructions, opts)
    end

    private

    def hearth_mail(record, action, opts)
      @app_name = HearthAuth.app_name
      @sign_in_url = new_user_session_url(**HearthAuth.url_options)
      devise_mail(record, action, {
        subject: I18n.t("hearth_auth.devise_mailer.#{action}.subject", app: @app_name),
        template_path: "hearth_auth/devise_mailer"
      }.merge(opts))
    end
  end
end
