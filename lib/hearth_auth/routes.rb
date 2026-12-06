module HearthAuth
  # `hearth_auth_routes` in config/routes.rb draws every sign-in and account
  # security route, with the same paths and names Wishlists and Whereabouts
  # had before the gem (user_two_factor_path, account_passkeys_path...).
  #
  # It replaces `devise_for :users`. Your app still draws its own account
  # page (`namespace :account { root ... }`), setup and invitation routes.
  module Routes
    def hearth_auth_routes(account: true)
      # No :registrations: accounts come from setup and invitations only.
      devise_for :users, skip: :registrations,
                         controllers: { sessions: "hearth_auth/sessions", passwords: "hearth_auth/passwords" }
      get  "users/two_factor",      to: "hearth_auth/two_factor#show",          as: :user_two_factor
      post "users/two_factor",      to: "hearth_auth/two_factor#create"
      post "users/passkey/options", to: "hearth_auth/passkey_sessions#options", as: :user_passkey_options
      post "users/passkey",         to: "hearth_auth/passkey_sessions#create",  as: :user_passkey_session
      return unless account

      scope "account", as: "account", module: "hearth_auth/account" do
        resource :password, only: :update
        resources :passkeys, only: [ :create, :update, :destroy ] do
          post :options, on: :collection
        end
        resource :two_factor, only: [ :new, :create, :destroy ], controller: "two_factor"
        resource :recovery_codes, only: :create
      end
    end
  end
end

require "action_dispatch/routing/mapper"
ActionDispatch::Routing::Mapper.include(HearthAuth::Routes)
