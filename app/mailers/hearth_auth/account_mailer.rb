module HearthAuth
  # Account email that isn't Devise's: the link that confirms a new email
  # address. Change the words in config/locales (hearth_auth.account_mailer.*),
  # or the whole email in app/views/hearth_auth/account_mailer/.
  class AccountMailer < HearthAuth.config.parent_mailer.constantize
    helper HearthAuth::ApplicationHelper

    # Sent to the new address, which only someone signed in to the account
    # can ask for (rate limited), never from a public form.
    def confirm_email_change(user, new_email, token)
      @user = user
      @new_email = new_email
      @app_name = HearthAuth.app_name
      @expires_in = HearthAuth.config.email_change_ttl.inspect
      # The app's public address, never the request's Host header.
      @confirm_url = user_email_change_url(token: token, **HearthAuth.url_options)

      mail(to: new_email, subject: I18n.t("hearth_auth.account_mailer.confirm_subject", app: @app_name))
    end
  end
end
