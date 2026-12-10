require "test_helper"

class SignupTest < ActionDispatch::IntegrationTest
  setup do
    create_user(email: "admin@example.com") # setup is done
    @invitation = Invitation.create!(group: Group.create!(name: "The Smiths"), email: "sam@example.com")
    @token = @invitation.raw_token
  end

  test "the join page offers a passkey or a password" do
    get invitation_path(@token)
    assert_response :success
    assert_select "[data-passkey-signup-target=passkeySection]"
    assert_select "input[type=password][data-passkey-signup-target=password]"
  end

  test "joins with a password" do
    post join_invitation_path(@token), params: { user: { display_name: "Sam", password: "a-long-password" } }
    assert_redirected_to root_path
    assert User.find_by!(email: "sam@example.com").password_set?
    assert @invitation.reload.accepted?
  end

  test "joins with a passkey and no password, then signs in with it" do
    post invitation_passkey_options_path(@token), params: { user: { display_name: "Sam" } }
    assert_response :success
    authenticator = new_authenticator
    credential = authenticator.create(challenge: response.parsed_body["challenge"])

    post join_invitation_path(@token), params: { user: { display_name: "Sam" }, passkey_credential: credential.to_json }
    assert_redirected_to root_path
    user = User.find_by!(email: "sam@example.com")
    assert_not user.password_set?
    assert_equal 1, user.passkeys.count

    delete destroy_user_session_path
    sign_in_with_passkey(authenticator)
    assert_response :success
    get root_path
    assert_response :success
  end

  test "passkey options check the profile first" do
    open_invite = Invitation.create!(group: @invitation.group)
    post invitation_passkey_options_path(open_invite.raw_token), params: { user: { display_name: "Sam", email: "" } }
    assert_response :unprocessable_content
    assert_match(/Email/, response.parsed_body["error"])
  end

  test "a passkey that doesn't verify keeps the account from being made" do
    post invitation_passkey_options_path(@token), params: { user: { display_name: "Sam" } }
    credential = new_authenticator.create(challenge: "not-the-challenge")
    post join_invitation_path(@token), params: { user: { display_name: "Sam" }, passkey_credential: credential.to_json }
    assert_response :unprocessable_content
    assert_not User.exists?(email: "sam@example.com")
    assert_not @invitation.reload.accepted?
  end

  test "an invitation works once" do
    post join_invitation_path(@token), params: { user: { display_name: "Sam", password: "a-long-password" } }
    delete destroy_user_session_path
    post join_invitation_path(@token), params: { user: { display_name: "Sam", password: "a-long-password" } }
    assert_response :not_found
  end
end
