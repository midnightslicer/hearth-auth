module HearthAuth
  # Set in config/initializers/hearth_auth.rb (the install generator writes
  # one). Values that can change while the app runs, like a name or SMTP
  # settings kept in the database, take a lambda.
  class Configuration
    # String or lambda. Defaults to the Rails application's module name.
    attr_accessor :app_name

    # Boolean or lambda: can the app send email now?
    attr_accessor :email_enabled

    # Hash or lambda returning { host:, protocol: } for links in emails.
    # Empty means Action Mailer's default_url_options.
    attr_accessor :url_options

    # The controller the gem's controllers inherit from (Devise's own
    # sign-in and password controllers use Devise.parent_controller).
    attr_accessor :parent_controller

    # The controller the account pages (passkeys, password, two-step) inherit
    # from. Point it at your Account::BaseController to share its filters.
    attr_accessor :account_parent_controller

    # The mailer invitation emails inherit from (for `from` and the layout).
    attr_accessor :parent_mailer

    # The page re-rendered when a password change fails, so the errors show
    # next to the form. It gets @user; define `load_account_page` in your
    # account parent controller to set anything else it needs.
    attr_accessor :account_template

    # Filters in your ApplicationController that look up current_user, and
    # so must not run before a password sign-in is checked for two-step
    # verification (Devise would sign the person straight in).
    attr_accessor :skip_before_password_sign_in

    # Boolean or lambda: offer "Email me a sign-in link" on the sign-in page.
    # Only shown while email_enabled is true as well.
    attr_accessor :email_sign_in

    # How long an emailed sign-in link and its code work.
    attr_accessor :email_sign_in_ttl

    # How long the link that confirms a new email address works.
    attr_accessor :email_change_ttl

    # How long a sign-in link an admin makes to hand over works
    # (User#generate_sign_in_link_token!).
    attr_accessor :handed_sign_in_link_ttl

    # How long an invitation link works.
    attr_accessor :invitation_ttl

    # The User fields the setup and invitation forms may set, besides email
    # and password (which are always allowed).
    attr_accessor :signup_fields

    # Boolean or lambda: does /setup ask for the code printed in the server
    # log? Off in development, so a fresh checkout sets up in one step.
    attr_accessor :setup_code_required

    # How many recovery codes are issued at a time.
    attr_accessor :recovery_code_count

    def initialize
      @app_name = -> { Rails.application.class.module_parent_name.titleize }
      @email_enabled = true
      @url_options = -> { {} }
      @parent_controller = "ApplicationController"
      @account_parent_controller = "ApplicationController"
      @parent_mailer = "ApplicationMailer"
      @account_template = "account/profiles/show"
      @skip_before_password_sign_in = [ :set_current_context ]
      @email_sign_in = true
      @email_sign_in_ttl = 20.minutes
      @handed_sign_in_link_ttl = 1.day
      @email_change_ttl = 1.day
      @invitation_ttl = 7.days
      @signup_fields = [ :display_name ]
      @setup_code_required = -> { !Rails.env.development? }
      @recovery_code_count = 10
    end
  end
end
