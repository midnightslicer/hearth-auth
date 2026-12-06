require "test_helper"

class InvitationMailerTest < ActionMailer::TestCase
  setup do
    @inviter = create_user(display_name: "Sarah")
    @invitation = Invitation.create!(group: Group.create!(name: "The Smiths"), email: "sam@example.com",
                                     invited_by: @inviter, note: "See you at Christmas")
  end

  test "names who invited them, to what, and links to join" do
    mail = HearthAuth::InvitationMailer.invite(@invitation, "https://app.example.com/invitations/abc")
    assert_equal [ "sam@example.com" ], mail.to
    assert_equal "Join The Smiths on Dummy", mail.subject
    [ mail.html_part, mail.text_part ].each do |part|
      body = part.body.to_s
      assert_includes body, "Sarah invited you"
      assert_includes body, "See you at Christmas"
      assert_includes body, "https://app.example.com/invitations/abc"
      assert_includes body, "7 days"
    end
    assert_includes mail.html_part.body.to_s, "<strong>The Smiths</strong>"
  end

  test "the group's name is escaped" do
    @invitation.group.update!(name: "<b>Smiths</b>")
    mail = HearthAuth::InvitationMailer.invite(@invitation, "https://app.example.com/invitations/abc")
    assert_includes mail.html_part.body.to_s, "&lt;b&gt;Smiths&lt;/b&gt;"
  end
end
