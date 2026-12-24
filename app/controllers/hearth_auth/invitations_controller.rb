module HearthAuth
  # Opening an invitation link. The link's token is the only credential:
  #
  # - someone new makes an account (passkey or password) and joins;
  # - someone already signed in confirms and joins (or, in an app where an
  #   account belongs to one group only, is asked to sign out first);
  # - someone with an account who isn't signed in is sent to sign in, and
  #   brought back here afterwards.
  #
  # The invitation model includes HearthAuth::Invitable. An app subclasses
  # this to put people in the group (the `join_group` hook below) and points
  # hearth_auth_routes at it with `controllers: { invitations: "invitations" }`.
  class InvitationsController < HearthAuth.config.parent_controller.constantize
    include Signup
    include NeverStored

    before_action :set_invitation
    before_action :require_signed_out, only: [ :passkey_options, :join ]
    rate_limit to: 10, within: 1.minute, only: [ :join, :passkey_options, :accept ], name: "invitation", with: -> {
      redirect_to invitation_path(params[:token]), alert: I18n.t("hearth_auth.rate_limited.short")
    }

    def show
      if current_user
        render(accept_signed_in? ? :accept : :signed_in)
      elsif @invitation.existing_user
        store_location_for(:user, invitation_path(params[:token]))
        render :sign_in_first
      else
        @user = new_signup_user(email: @invitation.email)
      end
    end

    def passkey_options
      render_signup_passkey_options(build_invited_user)
    end

    # A new account.
    def join
      @user = build_invited_user
      if attach_signup_credentials(@user) && create_member
        sign_in(:user, @user)
        after_join(@user)
        redirect_to after_join_path(@user), notice: join_notice(@user), status: :see_other
      else
        render :show, status: :unprocessable_content
      end
    end

    # Someone already signed in.
    def accept
      return redirect_to(invitation_path(params[:token])) unless current_user && accept_signed_in?

      unless @invitation.open_link? || @invitation.email == current_user.email
        return redirect_to(invitation_path(params[:token]),
                           alert: I18n.t("hearth_auth.invitations.wrong_email", email: @invitation.email))
      end

      joined = @invitation.class.transaction do
        raise ActiveRecord::Rollback unless @invitation.accept!
        raise ActiveRecord::Rollback if join_group(current_user) == false

        true
      end
      unless joined
        message = current_user.errors.full_messages.to_sentence.presence || I18n.t("hearth_auth.invitations.used")
        return redirect_to(invitation_path(params[:token]), alert: message)
      end

      after_join(current_user)
      redirect_to after_join_path(current_user), notice: accept_notice(current_user), status: :see_other
    end

    private

    # --- Hooks for the app's subclass ---------------------------------------

    # A new User for the form, with any defaults it shows (a suggested color).
    def new_signup_user(attributes = {})
      ::User.new(attributes)
    end

    # Called on the unsaved new account, before it's validated: set what
    # validation needs (the group it belongs to, a role from the invitation).
    def prepare_invited_user(user)
    end

    # Puts the person in the invitation's group, in the same transaction as
    # accepting it (and, for a new account, saving it). Return false (with
    # an error on the user) to undo it all.
    def join_group(user)
    end

    # Called after joining succeeds, outside the transaction: remember the
    # group in the session, say.
    def after_join(user)
    end

    # False where an account belongs to exactly one group, so someone signed
    # in is asked to sign out first instead of joining.
    def accept_signed_in?
      true
    end

    def after_join_path(_user)
      root_path
    end

    def join_notice(_user)
      I18n.t("hearth_auth.invitations.joined", group: invitation_group_name)
    end

    def accept_notice(_user)
      I18n.t("hearth_auth.invitations.accepted", group: invitation_group_name)
    end

    # The invitation, found by the link's raw token (preload what pages need).
    def find_invitation(raw_token)
      ::Invitation.find_by_raw_token(raw_token)
    end

    # -------------------------------------------------------------------------

    def invitation_group_name
      helpers.hearth_auth_invitation_group_name(@invitation)
    end

    def set_invitation
      @invitation = find_invitation(params[:token])
      render :invalid, status: :not_found, formats: :html unless @invitation&.pending?
    end

    def require_signed_out
      redirect_to invitation_path(params[:token]) if current_user
    end

    def build_invited_user
      user = new_signup_user(signup_params)
      user.email = @invitation.email if @invitation.email.present?
      prepare_invited_user(user)
      user
    end

    def create_member
      created = ::User.transaction do
        # Claim the invitation first: the conditional update makes it single
        # use even if the form is submitted twice at once.
        raise ActiveRecord::Rollback unless @invitation.accept!
        raise ActiveRecord::Rollback unless @user.save
        raise ActiveRecord::Rollback if join_group(@user) == false

        true
      end
      @user.errors.add(:base, I18n.t("hearth_auth.invitations.used")) unless created || @user.errors.any?
      created
    end
  end
end
