module HearthAuth
  # The first-run gate: until the first account exists, every page leads to
  # /setup. Include it in ApplicationController:
  #
  #   class ApplicationController < ActionController::Base
  #     include HearthAuth::SetupGate
  #   end
  #
  # HearthAuth::SetupController skips it. A controller of yours that must
  # work before setup (a health check, a backup restore) can too:
  # `skip_before_action :require_setup`.
  module SetupGate
    extend ActiveSupport::Concern

    included do
      before_action :require_setup
    end

    private

    # Someone signed in is an account, so there's nothing to count: one query
    # fewer on every page they open. warden.user only reads the session; unlike
    # current_user it can't sign anyone in, which matters before the two-step
    # check (see SessionsController).
    def require_setup
      return if warden.user(:user)

      redirect_to setup_path if SetupCode.pending?
    rescue ActiveRecord::NoDatabaseError, ActiveRecord::ConnectionNotEstablished, ActiveRecord::StatementInvalid
      redirect_to setup_path
    end
  end
end
