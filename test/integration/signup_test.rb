require "test_helper"

class SignupTest < ActionDispatch::IntegrationTest
  setup do
    create_user(email: "admin@example.com") # setup is done
    @invitation = Invitation.create!(group: Group.create!(name: "The Smiths"), email: "sam@example.com")
    @token = @invitation.raw_token
  end

  teardown do
    HearthAuth.config.email_enabled = true
    HearthAuth.config.email_sign_in = true
  end

  test "the join page asks how you'll sign in: a passkey, an emailed link or a password" do
    get invitation_path(@token)
    assert_response :success
    assert_select "fieldset.sign-in-choice:not([hidden])" do
      assert_select "input[type=radio][name=sign_in_with]", 3
      assert_select "input[type=radio][value=password][checked]"
      assert_select "input[type=radio][value=email]"
    end
    assert_select "[data-passkey-signup-target=passkeySection]"
    assert_select "[data-passkey-signup-target=emailSection]"
    assert_select "input[type=password][data-passkey-signup-target=password]"
  end

  test "joins to sign in with emailed links only, no password or passkey" do
    perform_enqueued_jobs do
      post join_invitation_path(@token), params: { sign_in_with: "email",
                                                   user: { display_name: "Sam", password: "ignored-password" } }
    end
    assert_redirected_to root_path
    user = User.find_by!(email: "sam@example.com")
    assert_not user.password_set?
    assert_equal 0, user.passkeys.count
    assert @invitation.reload.accepted?
    get account_root_path
    assert_match "You sign in with a link we email you", response.body

    delete destroy_user_session_path
    post user_email_sign_in_path, params: { user: { email: "sam@example.com" } }
    perform_enqueued_jobs
    url = ActionMailer::Base.deliveries.last.text_part.body.to_s[%r{http://\S+/users/sign_in_link\?token=\S+}]
    token = Rack::Utils.parse_query(URI(url).query)["token"]
    post user_sign_in_link_path, params: { token: token }
    get root_path
    assert_response :success
  end

  test "without email, there's no emailed-link choice, and asking for one still needs a password" do
    HearthAuth.config.email_enabled = false
    get invitation_path(@token)
    assert_select "input[type=radio][value=email]", false
    assert_select "fieldset.sign-in-choice[hidden]"

    post join_invitation_path(@token), params: { sign_in_with: "email", user: { display_name: "Sam" } }
    assert_response :unprocessable_content
    assert_not User.exists?(email: "sam@example.com")
    assert_select "input[type=radio][value=password]"
  end

  test "a failed join keeps the way to sign in that was chosen" do
    open_invite = Invitation.create!(group: @invitation.group)
    post join_invitation_path(open_invite.raw_token), params: { sign_in_with: "email", user: { display_name: "Sam", email: "" } }
    assert_response :unprocessable_content
    assert_select "fieldset.sign-in-choice[data-chosen=true]"
    assert_select "input[type=radio][value=email][checked]"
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
    # No account has that passkey, so the browser is told to forget it.
    assert_select "[data-passkey-signup-target=orphan][data-credential-id='#{credential["id"]}'][data-rp-id='www.example.com']"
  end

  test "a sign-up form not refusing a passkey names none to forget" do
    post join_invitation_path(@token), params: { user: { display_name: "Sam", password: "short" } }
    assert_response :unprocessable_content
    assert_select "[data-passkey-signup-target=orphan]", false
  end

  test "an invitation works once" do
    post join_invitation_path(@token), params: { user: { display_name: "Sam", password: "a-long-password" } }
    delete destroy_user_session_path
    post join_invitation_path(@token), params: { user: { display_name: "Sam", password: "a-long-password" } }
    assert_response :not_found
  end
end
