require "test_helper"

class EmailSignInTest < ActionDispatch::IntegrationTest
  setup do
    # Rate limit counters, so each test starts fresh.
    HearthAuth::EmailSignInsController.cache_store.clear
    @member = create_user
  end

  teardown do
    HearthAuth.config.email_enabled = true
    HearthAuth.config.email_sign_in = true
  end

  def ask_for_email(email = @member.email)
    post user_email_sign_in_path, params: { user: { email: email } }
    assert_redirected_to user_email_sign_in_path
  end

  # The link and code from the newest sign-in email.
  def emailed_link_and_code
    perform_enqueued_jobs
    mail = ActionMailer::Base.deliveries.last
    body = mail.text_part.body.to_s
    url = body[%r{http://\S+/users/sign_in_link\?token=\S+}]
    code = body[/^(\d{3} \d{3})$/, 1]
    [ url, code ]
  end

  def token_from(url)
    Rack::Utils.parse_query(URI(url).query)["token"]
  end

  test "the sign-in page offers an emailed link, and hides it without email" do
    get new_user_session_path
    assert_select "button[formaction='#{user_email_sign_in_path}'][formnovalidate]", /Email me a sign-in link/

    HearthAuth.config.email_enabled = false
    get new_user_session_path
    assert_select "button[formaction='#{user_email_sign_in_path}']", false
    get new_user_email_sign_in_path
    assert_redirected_to new_user_session_path
  end

  test "the emailed link signs in after tapping the button, and works once" do
    ask_for_email
    follow_redirect!
    assert_select "h1", "Check your email"
    url, code = emailed_link_and_code
    assert_equal [ @member.email ], ActionMailer::Base.deliveries.last.to
    assert_match(/\A\d{3} \d{3}\z/, code)

    # Opening the link (or an email scanner opening it) doesn't sign in.
    get url
    assert_response :success
    assert_select ".page-intro strong", @member.email
    get root_path
    assert_redirected_to new_user_session_path

    get url
    post user_sign_in_link_path, params: { token: token_from(url), remember_me: "1" }
    assert_redirected_to root_path
    assert cookies["remember_user_token"].present?
    get root_path
    assert_response :success

    delete destroy_user_session_path
    post user_sign_in_link_path, params: { token: token_from(url) }
    assert_redirected_to new_user_session_path
    assert_match(/expired or was already used/, flash[:alert])
  end

  test "the emailed code signs in on the device that asked" do
    ask_for_email
    _, code = emailed_link_and_code
    post user_email_sign_in_code_path, params: { code: code }
    assert_redirected_to root_path
    get root_path
    assert_response :success
    assert_empty @member.sign_in_links, "signing in uses up every link"
  end

  test "codes don't work in another browser" do
    ask_for_email
    _, code = emailed_link_and_code
    reset!
    post user_email_sign_in_code_path, params: { code: code }
    assert_redirected_to new_user_email_sign_in_path
  end

  test "a code can only be guessed a few times" do
    ask_for_email
    _, code = emailed_link_and_code
    HearthAuth::SignInLink::CODE_ATTEMPTS.times do
      post user_email_sign_in_code_path, params: { code: "000000" }
      assert_response :unprocessable_content
    end
    post user_email_sign_in_code_path, params: { code: code }
    assert_response :unprocessable_content
  end

  test "a code from an earlier email still works" do
    ask_for_email
    _, first_code = emailed_link_and_code
    ask_for_email
    _, second_code = emailed_link_and_code
    assert_not_equal first_code, second_code

    post user_email_sign_in_code_path, params: { code: first_code }
    assert_redirected_to root_path
  end

  test "an unknown email gets the same page and no email" do
    ask_for_email("nobody@example.com")
    follow_redirect!
    assert_select ".page-intro strong", "nobody@example.com"
    perform_enqueued_jobs
    assert_empty ActionMailer::Base.deliveries
    post user_email_sign_in_code_path, params: { code: "123456" }
    assert_response :unprocessable_content
  end

  test "only a few emails are sent while earlier links are still live" do
    4.times { ask_for_email }
    perform_enqueued_jobs
    assert_equal HearthAuth::SignInLink::LIVE_EMAILED_LIMIT, ActionMailer::Base.deliveries.size
  end

  test "asking too often from one place is slowed down" do
    5.times { |n| ask_for_email("someone#{n}@example.com") }
    post user_email_sign_in_path, params: { user: { email: @member.email } }
    assert_redirected_to new_user_email_sign_in_path
    assert_match(/Too many/, flash[:alert])
  end

  test "two-step verification is still asked for" do
    secret = HearthAuth::Totp.random_secret
    @member.enable_two_factor!(secret, HearthAuth::Totp.code_at(secret, HearthAuth::Totp.time_step))

    ask_for_email
    url, = emailed_link_and_code
    post user_sign_in_link_path, params: { token: token_from(url) }
    assert_redirected_to user_two_factor_path
    get root_path
    assert_redirected_to new_user_session_path, "not signed in by the link alone"

    post user_two_factor_path, params: { code: HearthAuth::Totp.code_at(secret, HearthAuth::Totp.time_step + 1) }
    assert_redirected_to root_path
  end

  test "an admin's handed-over link signs in, even without email set up" do
    HearthAuth.config.email_enabled = false
    token = @member.generate_sign_in_link_token!
    assert_nil @member.sign_in_links.sole.code_digest

    get user_sign_in_link_path(token: token)
    assert_response :success
    post user_sign_in_link_path, params: { token: token }
    assert_redirected_to root_path
  end

  test "a link opened on a computer signed in as someone else switches accounts" do
    other = create_user(email: "other@example.com")
    sign_in other
    token = @member.generate_sign_in_link_token!
    post user_sign_in_link_path, params: { token: token }
    assert_redirected_to root_path
    assert_equal @member.id, session["warden.user.user.key"].first.first
  end

  test "expired links and links of people signed out everywhere stop working" do
    token = @member.generate_sign_in_link_token!(expires_in: 1.minute)
    travel 2.minutes do
      get user_sign_in_link_path(token: token)
      assert_redirected_to new_user_session_path
    end

    token = @member.generate_sign_in_link_token!
    @member.sign_out_everywhere!
    get user_sign_in_link_path(token: token)
    assert_redirected_to new_user_session_path
  end

  test "changing email stops links sent to the old address" do
    token = @member.generate_sign_in_link_token!
    @member.update!(email: "new@example.com")
    get user_sign_in_link_path(token: token)
    assert_redirected_to new_user_session_path
  end

  test "a blank email is asked for again" do
    post user_email_sign_in_path, params: { user: { email: " " } }
    assert_response :unprocessable_content
    assert_select ".flash-alert", /Enter the email/
  end

  test "the forgot-password page offers a sign-in link instead" do
    get new_user_password_path
    assert_select "a[href='#{new_user_email_sign_in_path}']"
  end
end
