module HearthAuth
  # Opening the link that confirms a new email address. Like a sign-in link,
  # it opens a page with a button rather than acting straight away, because
  # email services open links to scan them. It doesn't need anyone signed
  # in: it may be opened on another device, and the link itself is the
  # proof (signed, and only sent to the new address by its account).
  class EmailChangesController < HearthAuth.config.parent_controller.constantize
    include NeverStored

    rate_limit to: 20, within: 10.minutes, only: :create, with: -> {
      redirect_to root_path, alert: I18n.t("hearth_auth.rate_limited.default")
    }

    before_action :load_change

    def show
    end

    def create
      if ::User.where.not(id: @user.id).exists?(email: @new_email)
        return redirect_to after_change_path, alert: I18n.t("hearth_auth.email_changes.taken")
      end

      @user.change_email_to!(@new_email)
      redirect_to after_change_path, notice: I18n.t("hearth_auth.emails.changed", email: @new_email), status: :see_other
    end

    private

    def load_change
      @token = params[:token].to_s
      @user, @new_email = ::User.find_by_email_change_token(@token)
      return if @user

      redirect_to after_change_path, alert: I18n.t("hearth_auth.email_changes.expired")
    end

    def after_change_path
      current_user ? account_root_path : new_user_session_path
    end
  end
end
