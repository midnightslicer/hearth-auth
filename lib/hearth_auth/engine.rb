module HearthAuth
  # Not an isolated engine: the controllers and views use the app's own route
  # helpers (new_user_session_path, account_root_path) and its layout, and
  # the app overrides any view by putting a file at the same path.
  class Engine < ::Rails::Engine
    # Hearth's Devise settings, as the Hearth apps had them. They
    # run before the app's config/initializers, so its devise.rb still wins.
    initializer "hearth_auth.devise_defaults", before: :load_config_initializers do
      Devise.setup do |config|
        # The same answer whether or not an email has an account.
        config.paranoid = true
        config.case_insensitive_keys = [ :email ]
        config.strip_whitespace_keys = [ :email ]
        config.skip_session_storage = [ :http_auth ]
        config.email_regexp = /\A[^@\s]+@[^@\s]+\z/
        config.password_length = 8..128
        config.remember_for = 30.days
        config.extend_remember_period = true
        config.expire_all_remember_me_on_sign_out = true
        config.reset_password_within = 6.hours
        # After a reset, sign in with the new password (and two-step, if on).
        config.sign_in_after_reset_password = false
        config.sign_out_via = :delete
        # Password reset and account notices, in Hearth's words, from the
        # app's own mailer (its address and layout).
        config.mailer = "HearthAuth::DeviseMailer"
        config.responder.error_status = :unprocessable_content
        config.responder.redirect_status = :see_other
      end
    end

    # The setup code, where the person who started a fresh server will look.
    config.after_initialize do
      next unless defined?(Rails::Server) && HearthAuth::SetupCode.required?

      begin
        next unless HearthAuth::SetupCode.pending?
      rescue ActiveRecord::ActiveRecordError
        next # database not ready; db:prepare runs before the server in Docker
      end

      $stdout.puts HearthAuth::SetupCode.banner
      $stdout.flush
    end

    initializer "hearth_auth.helpers" do
      ActiveSupport.on_load(:action_controller_base) do
        helper HearthAuth::ApplicationHelper
      end
    end
  end
end
