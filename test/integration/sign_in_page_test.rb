require "test_helper"

# /users/sign_in offers the ways to sign in, one tap each; the password
# form is a page of its own.
class SignInPageTest < ActionDispatch::IntegrationTest
  setup { @member = create_user }

  test "offers a passkey, then an emailed link, then a password, and no form" do
    get new_user_session_path
    assert_response :success
    options = css_select(".sign-in-options > .btn").map { |option| option.text.squish }
    assert_equal [ "Sign in with a passkey Use your fingerprint, face or device PIN", "Email me a sign-in link", "Sign in with a password" ], options
    assert_select "a[href='#{user_password_sign_in_path}']"
    assert_select "input[type=password]", false
    # The passkey button only appears where the browser can use one.
    assert_select "button[data-passkey-login-target=button][hidden]"
  end

  test "the password and emailed-link pages offer saved passkeys in the email field's autofill" do
    [ user_password_sign_in_path, new_user_email_sign_in_path ].each do |path|
      get path
      assert_select "[data-controller=passkey-login][data-passkey-login-autofill-value=true]" do
        assert_select "input[type=email][autocomplete='username webauthn'][autofocus][spellcheck=false][aria-describedby]"
      end
    end
  end

  test "the password page signs in" do
    get user_password_sign_in_path
    assert_response :success
    assert_select "form[action='#{user_session_path}'] input[type=password]"
    assert_select "a[href='#{new_user_session_path}']", "Other ways to sign in"
    assert_select "a[href='#{new_user_password_path}']", "Forgot your password?"

    post user_session_path, params: { user: { email: @member.email, password: "password" } }
    assert_redirected_to root_path
  end

  test "a wrong password comes back to the password page, not the options" do
    post user_session_path, params: { user: { email: @member.email, password: "wrong" } }
    assert_response :unprocessable_content
    assert_select "h1", "Sign in with your password"
    assert_select "input[type=email][value='#{@member.email}']"
    assert_match "Invalid", flash[:alert]
  end

  test "a page that needs signing in leads to the options" do
    get root_path
    assert_redirected_to new_user_session_url
  end

  test "someone signed in is sent on from the password page" do
    sign_in @member
    get user_password_sign_in_path
    assert_redirected_to root_path
  end

  test "too many password tries come back to the password page" do
    11.times { post user_session_path, params: { user: { email: @member.email, password: "wrong" } } }
    assert_redirected_to user_password_sign_in_path
    assert_match "Too many sign-in attempts", flash[:alert]
  end

  test "passkeys say how they unlock, with every device's words for the browser to pick from" do
    get new_user_session_path
    assert_select "[data-passkey-login-target=button] small.passkey-device-hint[data-controller=passkey-hint]",
                  "Use your fingerprint, face or device PIN" do |hint|
      texts = JSON.parse(hint.first["data-passkey-hint-texts-value"])
      assert_equal "Use Face ID or Touch ID", texts["apple_mobile"]
      assert_equal %w[android apple_mobile mac other phone windows], texts.keys.sort
    end

    sign_in create_user(email: "hint@example.com")
    get account_root_path
    assert_select "#passkeys p.account-note.passkey-device-hint[data-controller=passkey-hint]"
  end
end
