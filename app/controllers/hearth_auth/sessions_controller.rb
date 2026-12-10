module HearthAuth
  # Password sign-in. People with two-step verification on stop after the
  # password check and finish at HearthAuth::TwoFactorController; they are
  # not signed in until the code is accepted.
  class SessionsController < Devise::SessionsController
    include FinishesSignIn

    # Devise turns on params authentication for #create before any other
    # filter runs, so anything that calls `current_user` first would run
    # Warden's password strategy and sign the person in before we get to
    # check for two-step. Keep those lookups out of this request.
    HearthAuth.config.skip_before_password_sign_in.each do |filter|
      skip_before_action filter, only: :create, raise: false
    end

    rate_limit to: 10, within: 3.minutes, only: :create, with: -> {
      redirect_to new_user_session_path, alert: I18n.t("hearth_auth.rate_limited.sign_in")
    }

    def create
      user = ::User.find_for_authentication(email: sign_in_params[:email].to_s)
      if user&.two_factor_enabled? && user.valid_password?(sign_in_params[:password].to_s) && user.active_for_authentication?
        continue_to_two_factor(user, remember: remember_me_param(sign_in_params[:remember_me]))
      else
        super
      end
    end
  end
end
