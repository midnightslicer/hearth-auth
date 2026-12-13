module HearthAuth
  module Account
    # The account security pages. Inherits from
    # HearthAuth.config.account_parent_controller, so pointing that at your
    # own Account::BaseController shares its filters and `load_account_page`.
    class BaseController < HearthAuth.config.account_parent_controller.constantize
      include PasskeyCeremony

      before_action :authenticate_user!

      private

      # Hands fresh recovery codes to RecoveryCodesController#show through the
      # (encrypted) session. Rendering them straight from the POST would leave
      # Turbo showing nothing, because it only follows redirects from forms.
      def show_recovery_codes(codes, notice: nil)
        session[:new_recovery_codes] = codes
        redirect_to account_recovery_codes_path, notice: notice, status: :see_other
      end
    end
  end
end
