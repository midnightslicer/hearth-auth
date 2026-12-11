require "test_helper"

class EmailChangeTest < ActionDispatch::IntegrationTest
  setup do
    @member = create_user(email: "sam@example.com")
    sign_in @member
  end

  teardown do
    HearthAuth.config.email_enabled = true
  end

  def ask_to_change(email, password: "password")
    patch account_email_path, params: { email_change: { email: email, current_password: password } }
  end

  # The confirmation link in the newest email, and that email.
  def emailed_link
    perform_enqueued_jobs
    mail = ActionMailer::Base.deliveries.last
    [ mail.text_part.body.to_s[%r{http://\S+/users/email_change\?token=\S+}], mail ]
  end

  def token_from(url)
    Rack::Utils.parse_query(URI(url).query)["token"]
  end

  test "the account page has an email section, asking for the password if there is one" do
    get account_root_path
    assert_select "#email", /sam@example.com/
    assert_select "#email input[name='email_change[email]']"
    assert_select "#email input[name='email_change[current_password]']"

    @member.update_column(:encrypted_password, "")
    get account_root_path
    assert_select "#email input[name='email_change[current_password]']", false
  end

  test "a new address gets a link, and the email changes only when it's opened" do
    ask_to_change("Sam.New@Example.com ")
    assert_redirected_to account_root_path
    assert_equal "Check sam.new@example.com for a link to finish changing your email.", flash[:notice]

    url, mail = emailed_link
    assert_equal [ "sam.new@example.com" ], mail.to
    assert_equal "sam@example.com", @member.reload.email

    get url
    assert_response :success
    assert_select "form[action='#{user_email_change_path}']"
    assert_equal "sam@example.com", @member.reload.email, "opening the link (an email scanner, say) changes nothing"

    ActionMailer::Base.deliveries.clear
    post user_email_change_path, params: { token: token_from(url) }
    assert_redirected_to account_root_path
    assert_equal "sam.new@example.com", @member.reload.email
    perform_enqueued_jobs
    assert_equal [ [ "sam@example.com" ] ], ActionMailer::Base.deliveries.map(&:to), "the old address is told"

    post user_email_change_path, params: { token: token_from(url) }
    assert_equal I18n.t("hearth_auth.email_changes.expired"), flash[:alert]
  end

  test "the link works on another device, signed out" do
    ask_to_change("sam.new@example.com")
    url, = emailed_link
    sign_out @member
    post user_email_change_path, params: { token: token_from(url) }
    assert_redirected_to new_user_session_path
    assert_equal "sam.new@example.com", @member.reload.email
  end

  test "a wrong password changes nothing and sends nothing" do
    ask_to_change("sam.new@example.com", password: "wrong")
    assert_response :unprocessable_content
    assert_select "#email .flash-alert", /Current password is incorrect/
    assert_select "#password .flash-alert", false
    assert_enqueued_emails 0
  end

  test "the address must be new and not someone else's" do
    create_user(email: "taken@example.com")
    ask_to_change("taken@example.com")
    assert_select "#email .flash-alert", /already has an account here/
    ask_to_change("SAM@example.com")
    assert_select "#email .flash-alert", /already have/
    ask_to_change("not an email")
    assert_select "#email .flash-alert", /Email is invalid/
    assert_enqueued_emails 0
  end

  test "an account without a password confirms by email alone" do
    @member.update_column(:encrypted_password, "")
    patch account_email_path, params: { email_change: { email: "sam.new@example.com" } }
    url, = emailed_link
    post user_email_change_path, params: { token: token_from(url) }
    assert_equal "sam.new@example.com", @member.reload.email
  end

  test "signing out everywhere, or changing email first, stops a link working" do
    ask_to_change("sam.new@example.com")
    url, = emailed_link
    @member.sign_out_everywhere!
    post user_email_change_path, params: { token: token_from(url) }
    assert_equal "sam@example.com", @member.reload.email

    sign_in @member
    ask_to_change("first@example.com")
    first_url, = emailed_link
    ask_to_change("second@example.com")
    second_url, = emailed_link
    post user_email_change_path, params: { token: token_from(second_url) }
    post user_email_change_path, params: { token: token_from(first_url) }
    assert_equal "second@example.com", @member.reload.email
  end

  test "if the address was taken in the meantime, nothing changes" do
    ask_to_change("sam.new@example.com")
    url, = emailed_link
    create_user(email: "sam.new@example.com")
    post user_email_change_path, params: { token: token_from(url) }
    assert_equal I18n.t("hearth_auth.email_changes.taken"), flash[:alert]
    assert_equal "sam@example.com", @member.reload.email
  end

  test "a made-up or tampered link changes nothing" do
    get user_email_change_path(token: "nonsense")
    assert_equal I18n.t("hearth_auth.email_changes.expired"), flash[:alert]
  end

  test "without email, it changes straight away" do
    HearthAuth.config.email_enabled = false
    ask_to_change("sam.new@example.com")
    assert_redirected_to account_root_path
    assert_equal "sam.new@example.com", @member.reload.email
    assert_enqueued_emails 0
  end

  test "unused sign-in links stop working: they went to the old address" do
    token = @member.generate_sign_in_link_token!
    HearthAuth.config.email_enabled = false
    ask_to_change("sam.new@example.com")
    sign_out @member
    post user_sign_in_link_path, params: { token: token }
    assert_equal I18n.t("hearth_auth.sign_in_links.expired"), flash[:alert]
  end
end
