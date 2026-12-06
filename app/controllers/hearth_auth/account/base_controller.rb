module HearthAuth
  module Account
    # The account security pages. Inherits from
    # HearthAuth.config.account_parent_controller, so pointing that at your
    # own Account::BaseController shares its filters and `load_account_page`.
    class BaseController < HearthAuth.config.account_parent_controller.constantize
      include PasskeyCeremony

      before_action :authenticate_user!
    end
  end
end
