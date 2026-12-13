module HearthAuth
  # `hearth_auth_routes` in config/routes.rb draws every sign-in and account
  # security route, with the same paths and names the Hearth apps had
  # before the gem (user_two_factor_path, account_passkeys_path...).
  #
  # It replaces `devise_for :users`. It also draws first-run setup (/setup)
  # and invitation links (/invitations/:token); point them at your
  # subclasses with `controllers: { setup: "setup", invitations: "invitations" }`,
  # or leave either out with `setup: false` / `invitations: false`. Your app
  # still draws its own account page (`namespace :account { root ... }`).
  module Routes
    def hearth_auth_routes(account: true, setup: true, invitations: true, controllers: {})
      # No :registrations: accounts come from setup and invitations only.
      devise_for :users, skip: :registrations,
                         controllers: { sessions: "hearth_auth/sessions", passwords: "hearth_auth/passwords" }
      # /users/sign_in is the sign-in options (passkey, email link, password);
      # this is the password form.
      devise_scope :user do
        get "users/sign_in/password", to: "hearth_auth/sessions#password", as: :user_password_sign_in
      end
      get  "users/two_factor",      to: "hearth_auth/two_factor#show",          as: :user_two_factor
      post "users/two_factor",      to: "hearth_auth/two_factor#create"
      post "users/passkey/options", to: "hearth_auth/passkey_sessions#options", as: :user_passkey_options
      post "users/passkey",         to: "hearth_auth/passkey_sessions#create",  as: :user_passkey_session
      get  "users/email_sign_in/new",  to: "hearth_auth/email_sign_ins#new",    as: :new_user_email_sign_in
      get  "users/email_sign_in",      to: "hearth_auth/email_sign_ins#show",   as: :user_email_sign_in
      post "users/email_sign_in",      to: "hearth_auth/email_sign_ins#create"
      post "users/email_sign_in/code", to: "hearth_auth/email_sign_ins#verify", as: :user_email_sign_in_code
      # The token is a query parameter, so Rails' log filtering hides it.
      get  "users/sign_in_link",       to: "hearth_auth/sign_in_links#show",    as: :user_sign_in_link
      post "users/sign_in_link",       to: "hearth_auth/sign_in_links#create"
      hearth_auth_setup_routes(controllers.fetch(:setup, "hearth_auth/setup")) if setup
      hearth_auth_invitation_routes(controllers.fetch(:invitations, "hearth_auth/invitations")) if invitations
      return unless account

      # The link that confirms a new email address (from the account page).
      get  "users/email_change", to: "hearth_auth/email_changes#show", as: :user_email_change
      post "users/email_change", to: "hearth_auth/email_changes#create"
      scope "account", as: "account", module: "hearth_auth/account" do
        resource :email, only: :update
        resource :password, only: :update
        resources :passkeys, only: [ :create, :update, :destroy ] do
          post :options, on: :collection
        end
        resource :two_factor, only: [ :new, :create, :destroy ], controller: "two_factor"
        resource :recovery_codes, only: [ :show, :create ]
      end
    end

    private

    def hearth_auth_setup_routes(controller)
      get  "setup",                 to: "#{controller}#show",            as: :setup
      post "setup",                 to: "#{controller}#create"
      post "setup/unlock",          to: "#{controller}#unlock",          as: :setup_unlock
      post "setup/passkey_options", to: "#{controller}#passkey_options", as: :setup_passkey_options
    end

    def hearth_auth_invitation_routes(controller)
      get  "invitations/:token",                 to: "#{controller}#show",            as: :invitation
      post "invitations/:token/join",            to: "#{controller}#join",            as: :join_invitation
      post "invitations/:token/accept",          to: "#{controller}#accept",          as: :accept_invitation
      post "invitations/:token/passkey_options", to: "#{controller}#passkey_options", as: :invitation_passkey_options
    end
  end
end

require "action_dispatch/routing/mapper"
ActionDispatch::Routing::Mapper.include(HearthAuth::Routes)
