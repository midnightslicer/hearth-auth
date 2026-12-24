module HearthAuth
  # "Email me a sign-in link": takes an email address, sends a sign-in link
  # and a six-digit code to it, then shows a page for typing the code. The
  # code is for reading the email on one device (a phone) while signing in on
  # another (a tablet, a computer), where tapping the link wouldn't help.
  #
  # Like the rest of sign-in it's paranoid: the pages are the same whether or
  # not an address has an account. Codes only work in the browser that asked
  # for them; the link works anywhere.
  class EmailSignInsController < HearthAuth.config.parent_controller.constantize
    include FinishesSignIn
    include NeverStored
    include LimitsByVisitor

    before_action :require_email_sign_in
    before_action :redirect_if_signed_in, only: [ :new, :show ]
    before_action :load_pending, only: [ :show, :verify ]

    rate_limit to: 5, within: 15.minutes, only: :create, name: "email-sign-in", with: -> {
      redirect_to new_user_email_sign_in_path, alert: I18n.t("hearth_auth.rate_limited.email_sign_in")
    }
    rate_limit to: 10, within: 10.minutes, only: :verify, name: "email-sign-in-code", with: -> {
      redirect_to user_email_sign_in_path, alert: I18n.t("hearth_auth.rate_limited.default")
    }

    def new
      @email = session[:email_sign_in].try(:[], "email")
    end

    def create
      @email = params.dig(:user, :email).to_s.strip.downcase
      if @email.blank?
        flash.now[:alert] = I18n.t("hearth_auth.email_sign_in.blank_email")
        return render :new, status: :unprocessable_content
      end

      link_ids = pending_for?(@email) ? Array(session[:email_sign_in]["link_ids"]) : []
      user = ::User.find_for_authentication(email: @email)
      if user&.active_for_authentication? && SignInLink.can_email?(user)
        link = SignInLink.issue!(user, expires_in: HearthAuth.config.email_sign_in_ttl, with_code: true)
        SignInMailer.sign_in_link(user, link.token, link.code).deliver_later
      end
      # Codes from the last few emails all work, in case more than one arrives.
      # An address without an account gets an id too, 0, and every id is as
      # long as the next: the session cookie's length would tell them apart.
      link_ids = (link_ids + [ format("%012d", link&.id || 0) ]).last(SignInLink::LIVE_EMAILED_LIMIT)

      session[:email_sign_in] = { "email" => @email, "link_ids" => link_ids, "at" => Time.current.to_i }
      redirect_to user_email_sign_in_path, status: :see_other
    end

    # "Check your email", with the box for the code.
    def show
    end

    def verify
      links = SignInLink.live.emailed.includes(:user).where(id: @pending["link_ids"]).order(id: :desc)
      link = links.find { |candidate| candidate.claim_with_code!(params[:code]) }

      if link&.user&.active_for_authentication?
        session.delete(:email_sign_in)
        finish_sign_in(link.user, remember: remember_me_param(params[:remember_me]),
                                  notice: I18n.t("hearth_auth.email_sign_in.signed_in"))
      else
        flash.now[:alert] = I18n.t("hearth_auth.email_sign_in.wrong_code")
        render :show, status: :unprocessable_content
      end
    end

    private

    def require_email_sign_in
      return if HearthAuth.email_sign_in_enabled?

      redirect_to new_user_session_path, alert: I18n.t("hearth_auth.email_sign_in.off")
    end

    def redirect_if_signed_in
      redirect_to after_sign_in_path_for(current_user) if user_signed_in?
    end

    def pending_for?(email)
      pending = session[:email_sign_in]
      pending.is_a?(Hash) && pending["email"] == email && fresh?(pending)
    end

    def fresh?(pending)
      Time.at(pending["at"].to_i) > HearthAuth.config.email_sign_in_ttl.ago
    end

    def load_pending
      @pending = session[:email_sign_in]
      return if @pending.is_a?(Hash) && fresh?(@pending)

      session.delete(:email_sign_in)
      redirect_to new_user_email_sign_in_path, alert: I18n.t("hearth_auth.email_sign_in.start_again")
    end
  end
end
