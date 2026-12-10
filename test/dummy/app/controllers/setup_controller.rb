# What an app's setup looks like: the first account makes a group.
class SetupController < HearthAuth::SetupController
  private

  def new_signup_user(attributes = {})
    User.new({ color: "blue" }.merge(attributes))
  end

  def after_first_account(user)
    group = Group.new(name: params[:group_name].to_s.strip)
    unless group.save
      user.errors.add(:base, "Name your group.")
      return false
    end
    user.memberships.create!(group: group)
  end

  def after_setup_path
    root_path(welcome: 1)
  end
end
