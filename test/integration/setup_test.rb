require "test_helper"

class SetupTest < ActionDispatch::IntegrationTest
  setup do
    HearthAuth.config.setup_code_required = false
  end

  teardown do
    HearthAuth.config.setup_code_required = -> { !Rails.env.development? }
  end

  test "every page leads to setup until the first account exists" do
    get root_path
    assert_redirected_to setup_path
    get new_user_session_path
    assert_redirected_to setup_path
  end

  test "the setup page has the app's own fields and a passkey or password" do
    get setup_path
    assert_response :success
    assert_select "input[name=group_name]"
    assert_select "input[name='user[display_name]']"
    assert_select "[data-passkey-signup-target=passkeySection]"
    assert_select "input[type=password][data-passkey-signup-target=password]"
  end

  test "the first admin can't be email-only: a mail problem would lock everyone out" do
    get setup_path
    assert_select "input[type=radio][value=email]", false
    post setup_path, params: { sign_in_with: "email", group_name: "The Smiths",
                               user: { display_name: "Alex", email: "alex@example.com" } }
    assert_response :unprocessable_content
    assert_not User.exists?
  end

  test "makes the first account as an admin, with the app's group, and signs in" do
    post setup_path, params: { group_name: "The Smiths",
                               user: { display_name: "Alex", email: "alex@example.com", password: "a-long-password", color: "red" } }
    assert_redirected_to root_path(welcome: 1)
    user = User.find_by!(email: "alex@example.com")
    assert user.admin?
    assert_equal "red", user.color
    assert_equal [ "The Smiths" ], user.groups.map(&:name)
    follow_redirect!
    assert_response :success
  end

  test "makes the first account with a passkey" do
    post setup_passkey_options_path, params: { user: { display_name: "Alex", email: "alex@example.com" } }
    assert_response :success
    credential = new_authenticator.create(challenge: response.parsed_body["challenge"])
    post setup_path, params: { group_name: "The Smiths", user: { display_name: "Alex", email: "alex@example.com" },
                               passkey_credential: credential.to_json }
    assert_redirected_to root_path(welcome: 1)
    assert_equal 1, User.find_by!(email: "alex@example.com").passkeys.count
  end

  test "the app's hook can refuse, and nothing is saved" do
    post setup_path, params: { group_name: "", user: { display_name: "Alex", email: "alex@example.com", password: "a-long-password" } }
    assert_response :unprocessable_content
    assert_match "Name your group.", response.body
    assert_not User.exists?
  end

  test "fields outside signup_fields are ignored" do
    post setup_path, params: { group_name: "G", user: { display_name: "Alex", email: "alex@example.com", password: "a-long-password", admin: "0", id: 99 } }
    assert User.find_by!(email: "alex@example.com").admin?
  end

  test "once there's an account, setup is closed" do
    create_user
    get setup_path
    assert_redirected_to root_path
    post setup_path, params: { group_name: "G", user: { display_name: "Mallory", email: "m@example.com", password: "a-long-password" } }
    assert_redirected_to root_path
    assert_not User.exists?(email: "m@example.com")
  end

  test "outside development, the setup code is asked for first" do
    HearthAuth.config.setup_code_required = true
    get setup_path
    assert_response :success
    assert_select "input[name=code]"

    post setup_path, params: { group_name: "G", user: { display_name: "Alex", email: "alex@example.com", password: "a-long-password" } }
    assert_response :forbidden
    assert_not User.exists?

    post setup_unlock_path, params: { code: "wrong" }
    assert_response :unprocessable_content

    post setup_unlock_path, params: { code: HearthAuth::SetupCode.code.upcase.tr("-", " ") }
    assert_redirected_to setup_path
    get setup_path
    assert_select "input[name=group_name]"
  end

  test "a code in the link unlocks setup" do
    HearthAuth.config.setup_code_required = true
    get setup_path(code: HearthAuth::SetupCode.code)
    assert_redirected_to setup_path
    follow_redirect!
    assert_select "input[name=group_name]"
  end

  test "the setup code is four groups of four, stable, and printed by the banner" do
    code = HearthAuth::SetupCode.code
    assert_match(/\A[a-z2-7]{4}(-[a-z2-7]{4}){3}\z/, code)
    assert_equal code, HearthAuth::SetupCode.code
    assert_includes HearthAuth::SetupCode.banner, code
    assert_includes HearthAuth::SetupCode.banner, "Dummy is ready to set up"
  end
end
