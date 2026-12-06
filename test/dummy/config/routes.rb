Rails.application.routes.draw do
  hearth_auth_routes

  get  "invitations/:token",                 to: "invitations#show",            as: :invitation
  post "invitations/:token/join",            to: "invitations#join",            as: :join_invitation
  post "invitations/:token/passkey_options", to: "invitations#passkey_options", as: :invitation_passkey_options
  resources :invites, only: :create do
    post :resend, on: :member
  end

  root to: "home#show"

  namespace :account do
    root to: "profiles#show"
  end
end
