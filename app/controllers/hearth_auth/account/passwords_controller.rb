module HearthAuth
  module Account
    # Changes the password (asking for the current one), or sets a first one
    # for accounts created with a passkey.
    class PasswordsController < BaseController
      include Devise::Controllers::Rememberable

      rate_limit to: 10, within: 10.minutes, only: :update, with: -> {
        redirect_to account_root_path, alert: I18n.t("hearth_auth.rate_limited.default")
      }

      def update
        @user = current_user
        had_password = @user.password_set?
        remembered = remember_me_is_active?(@user)
        saved =
          if had_password
            @user.update_with_password(params.require(:user).permit(:current_password, :password))
          else
            @user.update(params.require(:user).permit(:password))
          end

        if saved
          # Changing the password rotates the session salt and forgets every
          # remembered device (HearthAuth::Authenticatable); stay signed in,
          # and remembered, here.
          bypass_sign_in(@user)
          remember_me(@user) if remembered
          redirect_to account_root_path, notice: I18n.t(had_password ? "hearth_auth.passwords.changed" : "hearth_auth.passwords.set")
        else
          failed = @user
          load_account_page if respond_to?(:load_account_page, true)
          @user = failed
          render HearthAuth.config.account_template, status: :unprocessable_content
        end
      end
    end
  end
end
