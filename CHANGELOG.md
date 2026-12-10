# Changelog

## 0.2.0 (unreleased)

Sign in with email, for people who have trouble with passwords and passkeys.

- "Email me a sign-in link" on the sign-in page and the forgot-password
  page. The email has a one-tap sign-in link and a six-digit code for
  signing in on another device. Both work once, for 20 minutes
  (`config.email_sign_in_ttl`). Two-step verification is still asked for.
- `User#generate_sign_in_link_token!`: a single-use sign-in link an admin
  can text or hand over, for servers without email (`config.handed_sign_in_link_ttl`, 1 day).
- `config.email_sign_in` turns the email option off. It's only offered while
  `email_enabled` is true.
- `sign_out_everywhere!`, `reset_sign_in_security!` and changing email now
  also cancel unused sign-in links.
- New `HearthAuth::FinishesSignIn` concern (the two-step handoff), shared by
  password and link sign-in.

**Database change.** Apps that already ran `hearth_auth:install` add this
migration (`bin/rails generate migration AddHearthAuthSignInLinks`):

```ruby
class AddHearthAuthSignInLinks < ActiveRecord::Migration[8.0]
  def change
    create_table :sign_in_links do |t|
      t.references :user, null: false, foreign_key: true
      t.string :token_digest, null: false
      t.string :code_digest
      t.integer :code_attempts, null: false, default: 0
      t.datetime :expires_at, null: false
      t.timestamps
    end
    add_index :sign_in_links, :token_digest, unique: true
  end
end
```

Apps that override `app/views/hearth_auth/sessions/new.html.erb` need to add
the "Email me a sign-in link" button themselves (copy it from the gem's view).

## 0.1.0 (2026-12-05)

First release: the sign-in code Wishlists and Whereabouts shared, moved into
a gem without changing how it behaves or what it stores.

- Password sign-in (Devise) with the two-step check before signing in, password reset, rate limits.
- Passkey sign-in, registration on the account page, and passkey-or-password sign-up (`HearthAuth::Signup`).
- Two-step verification (TOTP) with recovery codes; inline SVG QR code.
- `HearthAuth::Authenticatable` for User, `HearthAuth::Invitable` for Invitation, `HearthAuth::SendsInvitations`, `HearthAuth::InvitationMailer`.
- `hearth_auth_routes`, the `hearth_auth:install` generator, Hearth's Devise defaults.
- Stimulus controllers for passkeys, bundled from the gem's path.
- Test helpers: `HearthAuth::Test::FakeAuthenticator` and `IntegrationHelpers`.
