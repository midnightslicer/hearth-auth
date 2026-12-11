require "test_helper"

class DeviseMailerTest < ActionMailer::TestCase
  setup do
    @user = create_user(email: "sam@example.com")
  end

  test "Devise sends through the gem's mailer, from the app's own address" do
    assert_equal HearthAuth::DeviseMailer, Devise.mailer
    @user.send_reset_password_instructions
    perform_enqueued_jobs
    mail = ActionMailer::Base.deliveries.last
    assert_equal [ "no-reply@example.com" ], mail.from, "ApplicationMailer's default, not Devise's mailer_sender"
  end

  test "a password reset, in Hearth's words, with a link that works" do
    mail = HearthAuth::DeviseMailer.reset_password_instructions(@user, "abc123")
    assert_equal [ "sam@example.com" ], mail.to
    assert_equal "Choose a new password for Dummy", mail.subject
    [ mail.html_part, mail.text_part ].each do |part|
      body = part.body.to_s
      assert_includes body, "Someone asked to reset the password for sam@example.com on Dummy"
      assert_match %r{http://\S+/users/password/edit\?reset_password_token=abc123}, body
      assert_includes body, "6 hours"
      assert_includes body, "your password stays the same"
    end
  end

  test "the old address hears about a changed email" do
    @user.update_column(:email, "sam.new@example.com")
    mail = HearthAuth::DeviseMailer.email_changed(@user.reload, to: "sam@example.com")
    assert_equal [ "sam@example.com" ], mail.to
    assert_equal "Your Dummy email has changed", mail.subject
    body = mail.text_part.body.to_s
    assert_includes body, "now sam.new@example.com instead of sam@example.com"
    assert_includes body, "Didn't change it?"
  end

  test "a changed password, if the app turns that notice on" do
    mail = HearthAuth::DeviseMailer.password_change(@user)
    assert_equal "Your Dummy password has changed", mail.subject
    assert_includes mail.html_part.body.to_s, "The password for sam@example.com on Dummy was just changed."
  end

  test "an email address in the text is escaped in the HTML" do
    @user.update_column(:email, "<b>sam</b>@example.com")
    mail = HearthAuth::DeviseMailer.password_change(@user.reload)
    assert_not_includes mail.html_part.body.to_s, "<b>sam</b>"
  end
end
