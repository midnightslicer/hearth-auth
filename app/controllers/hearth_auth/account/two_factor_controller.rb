module HearthAuth
  module Account
    # Turns authenticator-app (TOTP) two-step verification on and off.
    class TwoFactorController < BaseController
      rate_limit to: 10, within: 10.minutes, only: [ :create, :destroy ], with: -> {
        redirect_to account_root_path, alert: I18n.t("hearth_auth.rate_limited.default")
      }

      # Turned on since this browser opened the page: a new secret needs the
      # old one turned off, with a code, first.
      before_action :require_two_factor_off, only: [ :new, :create ]

      def new
        # Kept in the (encrypted) session until confirmed, so reloading the
        # page doesn't invalidate a code someone already scanned.
        session[:pending_otp_secret] ||= Totp.random_secret
        load_setup
      end

      def create
        secret = session[:pending_otp_secret]
        return redirect_to(new_account_two_factor_path) if secret.blank?

        if (codes = current_user.enable_two_factor!(secret, params[:code]))
          session.delete(:pending_otp_secret)
          show_recovery_codes codes, notice: I18n.t("hearth_auth.two_factor.turned_on")
        else
          flash.now[:alert] = I18n.t("hearth_auth.two_factor.setup_wrong_code")
          load_setup
          render :new, status: :unprocessable_content
        end
      end

      def destroy
        if current_user.verify_second_factor!(params[:code])
          current_user.disable_two_factor!
          redirect_to account_root_path, notice: I18n.t("hearth_auth.two_factor.turned_off"), status: :see_other
        else
          redirect_to account_root_path, alert: I18n.t("hearth_auth.two_factor.still_on")
        end
      end

      private

      def require_two_factor_off
        redirect_to account_root_path, notice: I18n.t("hearth_auth.two_factor.already_on") if current_user.two_factor_enabled?
      end

      def load_setup
        @secret = session[:pending_otp_secret]
        @uri = Totp.provisioning_uri(@secret, account: current_user.email, issuer: HearthAuth.app_name)
        @qr_svg = QrCode.new(@uri).to_svg(label: I18n.t("hearth_auth.two_factor.qr_label"))
      end
    end
  end
end
