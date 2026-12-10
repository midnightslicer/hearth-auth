require "test_helper"

# Forms anyone can reach never email an address without an account: no
# mail spent on bots and typos. The page says the same thing either way.
class UnknownEmailTest < ActionDispatch::IntegrationTest
  setup { create_user }

  test "a password reset for an unknown address sends nothing, and looks the same" do
    assert_no_enqueued_emails do
      post user_password_path, params: { user: { email: "nobody@example.com" } }
    end
    unknown = [ response.status, response.location, flash[:notice] ]

    assert_enqueued_emails 1 do
      post user_password_path, params: { user: { email: "member@example.com" } }
    end
    assert_equal unknown, [ response.status, response.location, flash[:notice] ]
  end

  test "a sign-in link for an unknown address sends nothing" do
    assert_no_enqueued_emails do
      post user_email_sign_in_path, params: { user: { email: "nobody@example.com" } }
    end
    assert_redirected_to user_email_sign_in_path
  end

  test "setup sends nothing, even with an address" do
    User.delete_all
    HearthAuth.config.setup_code_required = false
    assert_no_enqueued_emails do
      post setup_path, params: { user: { display_name: "A", email: "a@example.com", password: "a-long-password" } }
    end
  ensure
    HearthAuth.config.setup_code_required = -> { !Rails.env.development? }
  end
end
