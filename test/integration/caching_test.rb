require "test_helper"

# What browsers and CDNs may keep, and how many queries sign-in costs a page.
class CachingTest < ActionDispatch::IntegrationTest
  test "pages with a link's token, a code or a secret are never stored" do
    user = create_user
    never_stored("a sign-in link") { get user_sign_in_link_path(token: user.generate_sign_in_link_token!) }
    never_stored("an expired sign-in link") { get user_sign_in_link_path(token: "gone") }
    never_stored("an email change") { get user_email_change_path(token: user.email_change_token("new@example.com")) }
    never_stored("a password reset") { get edit_user_password_path(reset_password_token: user.generate_password_reset_token!) }
    never_stored("asking for an emailed code") { post user_email_sign_in_path, params: { user: { email: user.email } } }
    never_stored("the emailed code") { get user_email_sign_in_path }
    never_stored("a wrong emailed code") { post user_email_sign_in_code_path, params: { code: "1" } }
    never_stored("a passkey challenge") { post user_passkey_options_path }
    never_stored("an invitation that isn't") { get invitation_path("gone") }
  end

  test "neither are the pages that turn on two-step and show recovery codes" do
    sign_in create_user
    never_stored("the two-step key") { get new_account_two_factor_path }
    assert_select "code.secret-key"
    never_stored("a wrong code, which shows the key again") { post account_two_factor_path, params: { code: "000000" } }
    secret = session[:pending_otp_secret]
    never_stored("turning it on") { post account_two_factor_path, params: { code: HearthAuth::Totp.code_at(secret, HearthAuth::Totp.time_step) } }
    never_stored("the recovery codes") { get account_recovery_codes_path }
    assert_select ".recovery-codes li", 10
  end

  test "nor the two-step code page and setup" do
    user = create_user
    user.update!(otp_secret: HearthAuth::Totp.random_secret, otp_enabled_at: Time.current)
    post user_session_path, params: { user: { email: user.email, password: "password" } }
    never_stored("the two-step step") { get user_two_factor_path }

    User.destroy_all
    never_stored("setup") { get setup_path(code: "typed-in-the-link") }
  end

  test "signing out empties the browser's cache, and nothing else of the site's" do
    sign_in create_user
    get root_path
    assert_nil response.headers["Clear-Site-Data"]
    delete destroy_user_session_path
    assert_equal '"cache"', response.headers["Clear-Site-Data"]
  end

  test "signed-in pages are never public" do
    sign_in create_user
    [ root_path, account_root_path ].each do |path|
      get path
      assert_match(/private|no-store/, response.headers["cache-control"])
    end
  end

  test "signing in costs a page one query" do
    sign_in create_user
    get root_path
    assert_equal 1, queries { get root_path }
    assert_equal 2, queries { get account_root_path } # and the passkeys
  end

  test "a signed-out page asks only whether anyone has an account" do
    create_user
    assert_equal 1, queries { get new_user_session_path }
  end

  test "a session for an account that's gone doesn't get past the setup gate" do
    user = create_user
    sign_in user
    get root_path
    assert_response :success
    User.delete_all
    get root_path
    assert_redirected_to setup_path
  end

  private
    # assert_queries_count leaves out what the query cache answered, and in
    # tests that cache lasts from one request to the next.
    def queries(&)
      count = 0
      ActiveSupport::Notifications.subscribed(->(*, payload) { count += 1 unless payload[:name] == "SCHEMA" }, "sql.active_record", &)
      count
    end

    def never_stored(what)
      yield
      assert_equal "no-store", response.headers["cache-control"], "#{what} (#{response.status})"
    end
end
