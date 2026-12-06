class InvitesController < ApplicationController
  include HearthAuth::SendsInvitations

  before_action :authenticate_user!

  def create
    invitation = Invitation.new(params.require(:invitation).permit(:email, :note).merge(group: Group.first, invited_by: current_user))
    issue_invitation(invitation)
    redirect_to root_path
  end

  def resend
    reissue_invitation(Invitation.find(params[:id]))
    redirect_to root_path
  end
end
