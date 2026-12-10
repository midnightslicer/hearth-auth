module HearthAuth
  # Signing in. /users/sign_in (#new) offers the ways to sign in: a
  # passkey, an emailed link, or a password, which opens #password.
  #
  # People with two-step verification on stop after the password check and
  # finish at HearthAuth::TwoFactorController; they are not signed in until
  # the code is accepted.
  class SessionsController < Devise::SessionsController
    include FinishesSignIn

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

    # The password form (Devise's own #new, on its own page).
    def password
      self.resource = resource_class.new(sign_in_params)
      clean_up_passwords(resource)
    end

    def create
      user = ::User.find_for_authentication(email: sign_in_params[:email].to_s)
      if user&.two_factor_enabled? && user.valid_password?(sign_in_params[:password].to_s) && user.active_for_authentication?
        continue_to_two_factor(user, remember: remember_me_param(sign_in_params[:remember_me]))
      else
        super
      end
    end

    private

    # A wrong password shows the password form again (with the email kept),
    # not the sign-in options.
    def auth_options
      super.merge(recall: "#{controller_path}#password")
    end
  end
end
