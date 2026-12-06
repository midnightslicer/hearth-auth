module HearthAuth
  module Account
    # Issues a fresh set of recovery codes (the old ones stop working). Asks
    # for a current code first, since the new codes are shown on screen.
    class RecoveryCodesController < BaseController
      rate_limit to: 10, within: 10.minutes, only: :create, with: -> {
        redirect_to account_root_path, alert: I18n.t("hearth_auth.rate_limited.default")
      }

      def create
        if current_user.verify_second_factor!(params[:code])
          @recovery_codes = current_user.regenerate_recovery_codes!
          render :show
        else
          redirect_to account_root_path, alert: I18n.t("hearth_auth.recovery_codes.wrong_code")
        end
      end
    end
  end
end
