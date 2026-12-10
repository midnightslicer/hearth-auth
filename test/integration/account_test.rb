require "test_helper"

class AccountTest < ActionDispatch::IntegrationTest
  setup do
    @member = create_user
    sign_in @member
  end

  test "the account page shows the sign-in sections" do
    get account_root_path
    assert_response :success
    assert_select "#passkeys [data-controller=passkey-register]"
    assert_select "#password input[name='user[current_password]']"
    assert_select "#two-factor a[href='#{new_account_two_factor_path}']"
  end

  test "a wrong current password shows the account page again with the error" do
    patch account_password_path, params: { user: { current_password: "wrong", password: "a-new-long-password" } }
    assert_response :unprocessable_content
    assert_select "h1", "Your account"
    assert_select "#error_explanation li", /Current password is invalid/
  end

  test "changing the password keeps you signed in here" do
    patch account_password_path, params: { user: { current_password: "password", password: "a-new-long-password" } }
    assert_redirected_to account_root_path
    assert @member.reload.valid_password?("a-new-long-password")
    get root_path
    assert_response :success
  end

  test "a passkey-only account sets a first password without a current one" do
    @member.update_column(:encrypted_password, "")
    patch account_password_path, params: { user: { password: "a-new-long-password" } }
    assert_redirected_to account_root_path
    assert_equal "Password set.", flash[:notice]
  end

  test "a last passkey can go while emailed sign-in links are offered" do
    @member.update_column(:encrypted_password, "")
    register_passkey
    passkey = @member.passkeys.sole

    delete account_passkey_path(passkey)
    assert_equal I18n.t("hearth_auth.passkeys.removed"), flash[:notice]
    assert_not Passkey.exists?(passkey.id)
  end

  test "the sign-in page offers a passkey and the app's wording" do
    sign_out @member
    get new_user_session_path
    assert_response :success
    assert_select "[data-controller=passkey-login] button[data-action='passkey-login#signIn']", /Sign in with a passkey/
    assert_select ".devise-links small", /Accounts are by invitation/
  end
end
