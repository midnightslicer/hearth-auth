module HearthAuth
  # Opening a sign-in link, from an email or handed over by an admin.
  #
  # The link opens a page with a "Sign in" button instead of signing in
  # straight away: some email services open every link in a message to check
  # it for malware, and that visit would use up a single-use link before the
  # person ever saw it.
  class SignInLinksController < HearthAuth.config.parent_controller.constantize
    include FinishesSignIn
    include NeverStored

    rate_limit to: 20, within: 10.minutes, only: :create, with: -> {
      redirect_to new_user_session_path, alert: I18n.t("hearth_auth.rate_limited.default")
    }

    before_action :load_link

    def show
    end

    def create
      user = @link.user
      unless user.active_for_authentication? && @link.claim!
        return redirect_to new_user_session_path, alert: I18n.t("hearth_auth.sign_in_links.expired")
      end

      # A shared computer, still signed in as someone else: nothing of theirs
      # stays, in the session or in what the browser kept.
      if user_signed_in? && current_user != user
        sign_out
        response.headers["Clear-Site-Data"] = '"cache"'
      end
      session.delete(:email_sign_in)
      finish_sign_in(user, remember: remember_me_param(params[:remember_me]),
                           notice: I18n.t("hearth_auth.email_sign_in.signed_in"))
    end

    private

    def load_link
      @token = params[:token].to_s
      @link = SignInLink.find_by_token(@token)
      return if @link

      redirect_to new_user_session_path, alert: I18n.t("hearth_auth.sign_in_links.expired")
    end
  end
end
