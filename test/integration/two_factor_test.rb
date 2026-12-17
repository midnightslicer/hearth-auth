require "test_helper"

class TwoFactorTest < ActionDispatch::IntegrationTest
  setup do
    @member = create_user
  end

  def enable_two_factor
    sign_in @member
    get new_account_two_factor_path
    assert_response :success
    assert_select ".qr-code"
    secret = css_select(".secret-key").first.text.delete(" ")
    post account_two_factor_path, params: { code: HearthAuth::Totp.code_at(secret, HearthAuth::Totp.time_step) }
    # Turbo only shows a form's response when it redirects.
    assert_redirected_to account_recovery_codes_path
    follow_redirect!
    assert_response :success
    codes = css_select(".recovery-codes code").map(&:text)
    assert_equal HearthAuth.config.recovery_code_count, codes.size
    delete destroy_user_session_path
    [ secret, codes ]
  end

  def password_step
    post user_session_path, params: { user: { email: @member.email, password: "password" } }
    assert_redirected_to user_two_factor_path
  end

  test "a wrong setup code leaves two-step verification off" do
    sign_in @member
    get new_account_two_factor_path
    post account_two_factor_path, params: { code: "000000" }
    assert_response :unprocessable_content
    assert_not @member.reload.two_factor_enabled?
  end

  test "password sign-in then needs the current code" do
    secret, = enable_two_factor
    password_step

    get root_path
    assert_redirected_to new_user_session_path, "not signed in after the password alone"

    post user_two_factor_path, params: { code: "000000" }
    assert_response :unprocessable_content

    post user_two_factor_path, params: { code: HearthAuth::Totp.code_at(secret, HearthAuth::Totp.time_step + 1) }
    assert_redirected_to root_path # back to the page asked for before signing in
    get root_path
    assert_response :success
  end

  test "a code can't be used twice" do
    secret, = enable_two_factor
    code = HearthAuth::Totp.code_at(secret, HearthAuth::Totp.time_step + 1)
    password_step
    post user_two_factor_path, params: { code: code }
    delete destroy_user_session_path

    password_step
    post user_two_factor_path, params: { code: code }
    assert_response :unprocessable_content
  end

  test "recovery codes work once each" do
    _, codes = enable_two_factor
    password_step
    post user_two_factor_path, params: { code: codes.first.upcase }
    assert_redirected_to root_path
    assert_equal HearthAuth.config.recovery_code_count - 1, @member.reload.recovery_codes_remaining
    delete destroy_user_session_path

    password_step
    post user_two_factor_path, params: { code: codes.first }
    assert_response :unprocessable_content
  end

  test "the code step can't be reached without the password" do
    enable_two_factor
    get user_two_factor_path
    assert_redirected_to new_user_session_path
    post user_two_factor_path, params: { code: "123456" }
    assert_redirected_to new_user_session_path
  end

  test "a wrong password never reaches the code step" do
    enable_two_factor
    post user_session_path, params: { user: { email: @member.email, password: "wrong" } }
    assert_response :unprocessable_content
  end

  test "turning it off needs a valid code" do
    secret, = enable_two_factor
    sign_in @member
    delete account_two_factor_path, params: { code: "000000" }
    assert @member.reload.two_factor_enabled?
    delete account_two_factor_path, params: { code: HearthAuth::Totp.code_at(secret, HearthAuth::Totp.time_step + 1) }
    assert_not @member.reload.two_factor_enabled?
  end

  test "new recovery codes are shown once, after a redirect, and replace the old ones" do
    secret, old_codes = enable_two_factor
    sign_in @member
    get account_recovery_codes_path
    assert_redirected_to account_root_path

    post account_recovery_codes_path, params: { code: HearthAuth::Totp.code_at(secret, HearthAuth::Totp.time_step + 1) }
    assert_redirected_to account_recovery_codes_path
    follow_redirect!
    new_codes = css_select(".recovery-codes code").map(&:text)
    assert_equal HearthAuth.config.recovery_code_count, new_codes.size
    assert_empty new_codes & old_codes

    get account_recovery_codes_path
    assert_redirected_to account_root_path
  end

  test "password managers offer the code when signing in, not on the account page" do
    enable_two_factor
    sign_in @member.reload
    get account_root_path
    assert_select "#recovery_code_confirm[autocomplete=off][data-1p-ignore][data-lpignore][data-bwignore]"
    delete destroy_user_session_path

    password_step
    follow_redirect!
    assert_select "input[name=code][autocomplete=one-time-code]"
  end

  test "resetting sign-in security clears two-step and passkeys, and signs out everywhere" do
    enable_two_factor
    sign_in @member
    register_passkey
    @member.reload.reset_sign_in_security!
    assert_not @member.reload.two_factor_enabled?
    assert_empty @member.passkeys

    get root_path
    assert_redirected_to new_user_session_path
  end
end
