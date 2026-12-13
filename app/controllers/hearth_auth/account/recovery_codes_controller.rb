module HearthAuth
  module Account
    # Issues a fresh set of recovery codes (the old ones stop working). Asks
    # for a current code first, since the new codes are shown on screen.
    class RecoveryCodesController < BaseController
      rate_limit to: 10, within: 10.minutes, only: :create, with: -> {
        redirect_to account_root_path, alert: I18n.t("hearth_auth.rate_limited.default")
      }

      # The codes arrive here through a redirect (a form response must
      # redirect for Turbo to show it) and are dropped from the session as
      # they're shown, so a reload or the back button can't bring them back.
      def show
        @recovery_codes = session.delete(:new_recovery_codes)
        redirect_to account_root_path if @recovery_codes.blank?
      end

      def create
        if current_user.verify_second_factor!(params[:code])
          show_recovery_codes current_user.regenerate_recovery_codes!
        else
          redirect_to account_root_path, alert: I18n.t("hearth_auth.recovery_codes.wrong_code")
        end
      end
    end
  end
end
