require "test_helper"

class InvitationsTest < ActionDispatch::IntegrationTest
  setup do
    Group.create!(name: "The Smiths")
    sign_in create_user
  end

  test "an invitation with an email is emailed, with a link to the app's own address" do
    HearthAuth.config.url_options = -> { { host: "family.example.com", protocol: "https" } }
    assert_enqueued_emails 1 do
      post invites_path, params: { invitation: { email: "sam@example.com" } }
    end
    assert_match %r{\Ahttps://family\.example\.com/invitations/}, flash[:invite_link]
    assert_equal "Invitation emailed to sam@example.com.", flash[:notice]
  ensure
    HearthAuth.config.url_options = -> { {} }
  end

  test "without email set up, the link is only shown" do
    HearthAuth.config.email_enabled = false
    assert_no_enqueued_emails do
      post invites_path, params: { invitation: { email: "sam@example.com" } }
    end
    assert flash[:invite_link].present?
    assert_equal "Invitation made. Copy the link below and send it however you like.", flash[:notice]
  ensure
    HearthAuth.config.email_enabled = true
  end

  test "resending makes a new link and stops the old one" do
    post invites_path, params: { invitation: { email: "" } }
    old_link = flash[:invite_link]
    post resend_invite_path(Invitation.last)
    assert_not_equal old_link, flash[:invite_link]
    assert_nil Invitation.find_by_raw_token(old_link.split("/").last)
  end
end

class InvitationJoinTest < ActionDispatch::IntegrationTest
  setup do
    @admin = create_user(email: "admin@example.com")
    @group = Group.create!(name: "The Smiths")
  end

  def invite(**attributes)
    invitation = Invitation.create!({ group: @group, invited_by: @admin }.merge(attributes))
    [ invitation, invitation.raw_token ]
  end

  test "a new person joins the group" do
    invitation, token = invite(email: "sam@example.com")
    get invitation_path(token)
    assert_select "h1", "Join The Smiths"
    assert_select "input[name='user[email]'][readonly][value='sam@example.com']"

    post join_invitation_path(token), params: { user: { display_name: "Sam", password: "a-long-password", email: "other@example.com" } }
    assert_redirected_to root_path
    assert_equal "Welcome to The Smiths!", flash[:notice]
    user = User.find_by!(email: "sam@example.com")
    assert_equal [ @group ], user.groups
    assert_equal @group.id, session[:joined_group]
    assert invitation.reload.accepted?
  end

  test "an invitation without a group starts one, and the app's hook can refuse" do
    _, token = invite(group: nil)
    get invitation_path(token)
    assert_select "h1", "Join Dummy"
    post join_invitation_path(token), params: { user: { display_name: "Sam", email: "sam@example.com", password: "a-long-password" } }
    assert_response :unprocessable_content
    assert_match "Name your group.", response.body
    assert_not User.exists?(email: "sam@example.com")

    post join_invitation_path(token), params: { group_name: "Sam's", user: { display_name: "Sam", email: "sam@example.com", password: "a-long-password" } }
    assert_redirected_to root_path
    assert_equal [ "Sam's" ], User.find_by!(email: "sam@example.com").groups.map(&:name)
  end

  test "someone signed in confirms and joins" do
    _, token = invite
    member = create_user
    sign_in member
    get invitation_path(token)
    assert_select "h1", "Join The Smiths?"
    post accept_invitation_path(token)
    assert_redirected_to root_path
    assert_equal "You've joined The Smiths.", flash[:notice]
    assert_equal [ @group ], member.groups.reload
  end

  test "someone signed in can't use an invitation sent to another address" do
    _, token = invite(email: "sam@example.com")
    sign_in create_user
    post accept_invitation_path(token)
    assert_redirected_to invitation_path(token)
    assert_match "sent to sam@example.com", flash[:alert]
  end

  test "someone signed in can't make another account from the link" do
    _, token = invite
    sign_in create_user
    post join_invitation_path(token), params: { user: { display_name: "Sam", email: "sam@example.com", password: "a-long-password" } }
    assert_redirected_to invitation_path(token)
    assert_not User.exists?(email: "sam@example.com")
  end

  test "someone with an account is sent to sign in, then brought back" do
    create_user(email: "sam@example.com")
    _, token = invite(email: "sam@example.com")
    get invitation_path(token)
    assert_select "h1", "You already have an account"
    post user_session_path, params: { user: { email: "sam@example.com", password: "password" } }
    assert_redirected_to invitation_path(token)
  end

  test "a used or unknown link says so" do
    get invitation_path("nope")
    assert_response :not_found
    assert_select "h1", "This invitation can't be used"
    assert_match "7 days", response.body
  end

  test "where an account has one group, someone signed in is asked to sign out" do
    _, token = invite
    sign_in create_user
    InvitationsController.class_eval { def accept_signed_in? = false }
    get invitation_path(token)
    assert_select "h1", "You're already signed in"
    post accept_invitation_path(token)
    assert_redirected_to invitation_path(token)
  ensure
    InvitationsController.send(:remove_method, :accept_signed_in?)
  end
end
