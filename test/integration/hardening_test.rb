require "test_helper"

# Ways round sign-in that a security review found, each closed.
class HardeningTest < ActionDispatch::IntegrationTest
  WRONG = "not the password".freeze

  test "asking for a sign-in email leaves the same size of cookie, account or not" do
    member = create_user(email: "known@example.com")
    sizes = [ member.email, "other@example.com" ].map do |email|
      Array.new(HearthAuth::SignInLink::LIVE_EMAILED_LIMIT + 1) do
        post user_email_sign_in_path, params: { user: { email: email } }
        CGI.unescape(response.headers["set-cookie"].to_s[/_session=([^;]*)/, 1]).size
      end.tap { reset!; Rails.cache.clear }
    end
    assert_equal(*sizes)
  end

  test "a wrong password takes as much hashing whatever the account signs in with" do
    create_user(email: "password@example.com")
    create_user(email: "two-step@example.com").update!(otp_secret: HearthAuth::Totp.random_secret, otp_enabled_at: Time.current)
    create_user(email: "passkey@example.com").update_column(:encrypted_password, "")

    counts = %w[password two-step passkey nobody].index_with { |name| hashings { try_password("#{name}@example.com") } }
    assert_equal 1, counts.values.uniq.size, counts.inspect
  end

  test "a wrong password with two-step on shows the form again, like any other" do
    pages = [ create_user, create_user(email: "two@example.com") ].each_with_index.map do |user, index|
      user.update!(otp_secret: HearthAuth::Totp.random_secret, otp_enabled_at: Time.current) if index == 1
      try_password(user.email)
      assert_response :unprocessable_content
      assert_select "input[name='user[email]'][value='#{user.email}']"
      flash[:alert]
    end
    assert_equal 1, pages.uniq.size
    assert pages.first.present?
  end

  test "changing address within one IPv6 network doesn't start the limit again" do
    create_user
    10.times { |index| try_password("member@example.com", from: "2001:db8:1:2::#{index + 1}") }
    assert_response :unprocessable_content
    try_password("member@example.com", from: "2001:db8:1:2:ffff::1")
    assert_redirected_to user_password_sign_in_path

    try_password("member@example.com", from: "2001:db8:1:3::1")
    assert_response :unprocessable_content, "the network next door has its own"
  end

  test "someone signed in can't start the limit on codes again from another address" do
    user = create_user
    user.update!(otp_secret: HearthAuth::Totp.random_secret, otp_enabled_at: Time.current)
    sign_in user
    11.times { |index| delete account_two_factor_path, params: { code: "000000" }, headers: { "REMOTE_ADDR" => "203.0.113.#{index + 1}" } }
    assert_equal I18n.t("hearth_auth.rate_limited.default"), flash[:alert]
  end

  test "a session that began two-step setup can't replace the one turned on since" do
    user = create_user
    sign_in user
    get new_account_two_factor_path
    pending = session[:pending_otp_secret]
    user.update!(otp_secret: HearthAuth::Totp.random_secret, otp_enabled_at: Time.current)

    post account_two_factor_path, params: { code: HearthAuth::Totp.code_at(pending, HearthAuth::Totp.time_step) }
    assert_redirected_to account_root_path
    assert_not_equal pending, user.reload.otp_secret
  end

  test "a new password stops an email change somebody else asked for" do
    user = create_user
    token = user.email_change_token("intruder@example.com")
    user.update!(password: "a new password")

    post user_email_change_path, params: { token: token }
    assert_equal "member@example.com", user.reload.email
  end

  test "a recovery code works once, even for two requests at the same time" do
    user = create_user
    user.update!(otp_secret: HearthAuth::Totp.random_secret, otp_enabled_at: Time.current)
    code = user.regenerate_recovery_codes!.first
    first, second = User.find(user.id), User.find(user.id)

    assert first.verify_second_factor!(code)
    assert_not second.verify_second_factor!(code)
  end

  test "signing out empties the browser's cache though the session had already ended" do
    user = create_user
    sign_in user
    get root_path
    user.sign_out_everywhere!
    delete destroy_user_session_path
    assert_equal '"cache"', response.headers["Clear-Site-Data"]
  end

  test "signing in by link over somebody else leaves nothing of theirs" do
    sign_in create_user
    get new_account_two_factor_path
    theirs = session[:pending_otp_secret]

    other = create_user(email: "other@example.com")
    post user_sign_in_link_path, params: { token: other.generate_sign_in_link_token! }
    assert_equal '"cache"', response.headers["Clear-Site-Data"]
    get new_account_two_factor_path
    assert_response :success
    assert_not_equal theirs, session[:pending_otp_secret]
  end

  test "a passkey response that isn't one is refused, not an error" do
    sign_in create_user
    authenticator = register_passkey
    delete destroy_user_session_path
    post user_passkey_options_path, as: :json
    post user_passkey_session_path, params: { credential: { id: authenticator.encoded_id, response: "x" } }, as: :json
    assert_response :unprocessable_content
  end

  private

  def try_password(email, from: "203.0.113.7")
    post user_session_path, params: { user: { email: email, password: WRONG } }, headers: { "REMOTE_ADDR" => from }
  end

  # How many times bcrypt ran.
  def hashings
    count = 0
    original = BCrypt::Engine.method(:hash_secret)
    BCrypt::Engine.define_singleton_method(:hash_secret) { |*args| count += 1; original.call(*args) }
    yield
    count
  ensure
    BCrypt::Engine.define_singleton_method(:hash_secret, original)
  end
end
