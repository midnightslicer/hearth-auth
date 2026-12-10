Rails.application.routes.draw do
  hearth_auth_routes controllers: { setup: "setup", invitations: "invitations" }
  resources :invites, only: :create do
    post :resend, on: :member
  end

  root to: "home#show"

  namespace :account do
    root to: "profiles#show"
  end
end
