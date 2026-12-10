require "test_helper"

# /users/sign_in offers the ways to sign in, one tap each; the password
# form is a page of its own.
class SignInPageTest < ActionDispatch::IntegrationTest
  setup { @member = create_user }

  test "offers a passkey, then an emailed link, then a password, and no form" do
    get new_user_session_path
    assert_response :success
    options = css_select(".sign-in-options > .btn").map { |option| option.text.squish }
    assert_equal [ "Sign in with a passkey", "Email me a sign-in link", "Sign in with a password" ], options
    assert_select "a[href='#{user_password_sign_in_path}']"
    assert_select "input[type=password]", false
    # The passkey button only appears where the browser can use one.
    assert_select "button[data-passkey-login-target=button][hidden]"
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
end
