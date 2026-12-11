module HearthAuth
  module Account
    # "Change email" on the account page. While the app can send email, the
    # new address gets a link to confirm it (HearthAuth::EmailChangesController),
    # so a typo or someone else at the keyboard can't move the account to an
    # address its owner doesn't read. Without email, it changes straight
    # away. Either way the current password is asked for, if there is one.
    class EmailsController < BaseController
      rate_limit to: 5, within: 10.minutes, only: :update, with: -> {
        redirect_to account_root_path, alert: I18n.t("hearth_auth.rate_limited.default")
      }

      def update
        user = current_user
        @email_change = HearthAuth::EmailChange.new(user: user, **params.require(:email_change).permit(:email, :current_password))

        if !@email_change.valid?
          load_account_page if respond_to?(:load_account_page, true)
          @user = user
          render HearthAuth.config.account_template, status: :unprocessable_content
        elsif HearthAuth.email_enabled?
          new_email = @email_change.email
          HearthAuth::AccountMailer.confirm_email_change(user, new_email, user.email_change_token(new_email)).deliver_later
          redirect_to account_root_path, notice: I18n.t("hearth_auth.emails.sent", email: new_email)
        else
          user.change_email_to!(@email_change.email)
          redirect_to account_root_path, notice: I18n.t("hearth_auth.emails.changed", email: user.email)
        end
      end
    end
  end
end
