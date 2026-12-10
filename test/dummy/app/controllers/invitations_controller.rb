# What an app's join flow looks like: joining puts you in the group, or
# starts a new one for an invitation without a group.
class InvitationsController < HearthAuth::InvitationsController
  private

  def join_group(user)
    group = @invitation.group || Group.new(name: params[:group_name].to_s.strip)
    unless group.save
      user.errors.add(:base, "Name your group.")
      return false
    end
    user.memberships.find_or_create_by!(group: group)
  end

  def after_join(user)
    session[:joined_group] = user.groups.last.id
  end
end
