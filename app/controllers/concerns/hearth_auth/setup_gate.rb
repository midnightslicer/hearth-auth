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

    def require_setup
      redirect_to setup_path if SetupCode.pending?
    rescue ActiveRecord::NoDatabaseError, ActiveRecord::ConnectionNotEstablished, ActiveRecord::StatementInvalid
      redirect_to setup_path
    end
  end
end
