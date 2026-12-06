# The smallest join flow an app could have, built on HearthAuth::Signup.
class InvitationsController < ApplicationController
  include HearthAuth::Signup

  before_action :set_invitation

  def show
    @user = User.new(email: @invitation.email)
  end

  def passkey_options
    render_signup_passkey_options(build_user)
  end

  def join
    @user = build_user
    joined = attach_signup_passkey(@user) && User.transaction do
      raise ActiveRecord::Rollback unless @invitation.accept! && @user.save

      true
    end
    if joined
      sign_in(:user, @user)
      redirect_to root_path
    else
      render :show, status: :unprocessable_content
    end
  end

  private

  def set_invitation
    @invitation = Invitation.find_by_raw_token(params[:token])
    head :not_found unless @invitation&.pending?
  end

  def build_user
    user = User.new(params.require(:user).permit(:display_name, :email, :password))
    user.email = @invitation.email if @invitation.email.present?
    user
  end
end
