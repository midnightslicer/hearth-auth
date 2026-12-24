module HearthAuth
  # First-run setup: one page that creates the first (admin) account, with a
  # passkey or a password. Until then HearthAuth::SetupGate sends every page
  # here.
  #
  # A fresh server is open to whoever reaches it first, so outside
  # development the page first asks for the setup code printed in the
  # server's log (HearthAuth::SetupCode). Opening /setup?code=... skips
  # typing it.
  #
  # An app that makes a group with the first account (a household, a
  # budget) subclasses this and fills in the hooks below; see README.md.
  # Point hearth_auth_routes at it with `controllers: { setup: "setup" }`.
  class SetupController < HearthAuth.config.parent_controller.constantize
    include Signup
    include NeverStored

    skip_before_action :require_setup, raise: false
    before_action :require_no_users!
    before_action :require_unlocked, except: :unlock

    rate_limit to: 10, within: 5.minutes, only: :unlock, name: "setup-unlock", with: -> {
      redirect_to setup_path, alert: I18n.t("hearth_auth.rate_limited.default")
    }

    def show
      @user = new_signup_user
    end

    def unlock
      if SetupCode.valid?(params[:code])
        session[:setup_unlocked] = true
        redirect_to setup_path
      else
        flash.now[:alert] = I18n.t("hearth_auth.setup.wrong_code")
        render :unlock, status: :unprocessable_content
      end
    end

    def passkey_options
      render_signup_passkey_options(build_first_user)
    end

    def create
      @user = build_first_user

      if attach_signup_credentials(@user) && create_first_account
        session.delete(:setup_unlocked)
        sign_in(:user, @user)
        redirect_to after_setup_path, notice: I18n.t("hearth_auth.setup.done"), status: :see_other
      else
        render :show, status: :unprocessable_content
      end
    end

    private

    # --- Hooks for the app's subclass ---------------------------------------

    # A new User for the form, with any defaults it shows (a suggested color).
    def new_signup_user(attributes = {})
      ::User.new(attributes)
    end

    # Called on the unsaved first account, before it's validated: make it an
    # admin, give it an unsaved group it belongs to. The default sets `admin`
    # where the User has one.
    def prepare_first_account(user)
      user.admin = true if user.respond_to?(:admin=)
    end

    # Called after the first account is saved, in the same transaction:
    # create the group and the membership, save settings. Return false (with
    # an error on the user) to undo it all.
    def after_first_account(user)
    end

    def after_setup_path
      root_path
    end

    # The first admin needs a password or a passkey: with email-only sign-in,
    # a broken mail setting would leave nobody able to make a sign-in link.
    def offer_email_only_signup?
      false
    end

    # -------------------------------------------------------------------------

    def build_first_user
      new_signup_user(signup_params).tap { |user| prepare_first_account(user) }
    end

    def create_first_account
      created = ::User.transaction do
        # Two setups at once: only the first one makes an account.
        raise ActiveRecord::Rollback unless SetupCode.pending?
        raise ActiveRecord::Rollback unless @user.save
        raise ActiveRecord::Rollback if after_first_account(@user) == false

        true
      end
      @user.errors.add(:base, I18n.t("hearth_auth.setup.already_done")) unless created || @user.errors.any?
      created
    end

    def require_no_users!
      redirect_to root_path unless SetupCode.pending?
    end

    def require_unlocked
      return if !SetupCode.required? || session[:setup_unlocked]

      if params[:code].present? && SetupCode.valid?(params[:code])
        session[:setup_unlocked] = true
        redirect_to setup_path if request.get?
      else
        render :unlock, status: (request.get? ? :ok : :forbidden), formats: :html
      end
    end
  end
end
