module HearthAuth
  module Account
    # The account security pages. Inherits from
    # HearthAuth.config.account_parent_controller, so pointing that at your
    # own Account::BaseController shares its filters and `load_account_page`.
    class BaseController < HearthAuth.config.account_parent_controller.constantize
      include PasskeyCeremony
      include NeverStored
      include LimitsByVisitor

      before_action :authenticate_user!

      private

      # Signed in, so it's the account that counts, wherever it's used from.
      def rate_limit_key
        "account-#{current_user.id}"
      end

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
