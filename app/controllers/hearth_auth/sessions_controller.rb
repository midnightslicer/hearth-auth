module HearthAuth
  # Signing in. /users/sign_in (#new) offers the ways to sign in: a
  # passkey, an emailed link, or a password, which opens #password.
  #
  # People with two-step verification on stop after the password check and
  # finish at HearthAuth::TwoFactorController; they are not signed in until
  # the code is accepted.
  class SessionsController < Devise::SessionsController
    include FinishesSignIn
    include LimitsByVisitor

    prepend_before_action :require_no_authentication, only: :password

    # Devise turns on params authentication for #create before any other
    # filter runs, so anything that calls `current_user` first would run
    # Warden's password strategy and sign the person in before we get to
    # check for two-step. Keep those lookups out of this request.
    HearthAuth.config.skip_before_password_sign_in.each do |filter|
      skip_before_action filter, only: :create, raise: false
    end

    rate_limit to: 10, within: 3.minutes, only: :create, with: -> {
      redirect_to user_password_sign_in_path, alert: I18n.t("hearth_auth.rate_limited.sign_in")
    }

    # Signing out empties what this browser kept of the app, such as photos
    # an app lets it keep for good, and pages the Back button could show. Only
    # the cache: "storage" would take the service worker and push with it.
    # Before Devise's filters, one of which answers by itself when the session
    # had already ended (signed out everywhere, say): the photos are still here.
    prepend_before_action(only: :destroy) { response.headers["Clear-Site-Data"] = '"cache"' }

    # The password form (Devise's own #new, on its own page).
    def password
      self.resource = resource_class.new(sign_in_params)
      clean_up_passwords(resource)
    end

    def create
      user = ::User.find_for_authentication(email: sign_in_params[:email].to_s)
      return super unless user&.two_factor_enabled? && sign_in_params[:password].present?
      return refuse_password unless user.valid_password?(sign_in_params[:password].to_s)
      return super unless user.active_for_authentication?

      continue_to_two_factor(user, remember: remember_me_param(sign_in_params[:remember_me]))
    end

    private

    # What Devise does with a wrong password, without checking it again: the
    # second check would take long enough to tell that the account exists.
    def refuse_password
      request.env["devise.allow_params_authentication"] = false
      throw :warden, auth_options.merge(message: :invalid)
    end

    # A wrong password shows the password form again (with the email kept),
    # not the sign-in options.
    def auth_options
      super.merge(recall: "#{controller_path}#password")
    end
  end
end
