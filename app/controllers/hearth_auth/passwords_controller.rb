module HearthAuth
  # Devise's password reset, rate limited so the form can't be used to flood
  # someone's inbox.
  class PasswordsController < Devise::PasswordsController
    include NeverStored
    include LimitsByVisitor

    rate_limit to: 5, within: 15.minutes, only: :create, with: -> {
      redirect_to new_user_password_path, alert: I18n.t("hearth_auth.rate_limited.password_reset")
    }
  end
end
