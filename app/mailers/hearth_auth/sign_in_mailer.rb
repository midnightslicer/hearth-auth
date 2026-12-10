module HearthAuth
  # The "Email me a sign-in link" email: a button that signs in, and a code
  # for typing on another device. Change the words in config/locales
  # (hearth_auth.sign_in_mailer.*), or the whole email in
  # app/views/hearth_auth/sign_in_mailer/sign_in_link.{html,text}.erb.
  class SignInMailer < HearthAuth.config.parent_mailer.constantize
    helper HearthAuth::ApplicationHelper

    def sign_in_link(user, token, code)
      @user = user
      @code = code
      @app_name = HearthAuth.app_name
      @expires_in = HearthAuth.config.email_sign_in_ttl.inspect
      # The mailer's URL options (the app's public address), never the
      # request's Host header: a forged one would send the token elsewhere.
      @sign_in_url = user_sign_in_link_url(token: token, **HearthAuth.url_options)

      mail(to: user.email, subject: I18n.t("hearth_auth.sign_in_mailer.subject", app: @app_name))
    end
  end
end
