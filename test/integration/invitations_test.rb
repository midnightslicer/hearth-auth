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
