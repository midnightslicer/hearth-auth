# Changelog

## 0.4.0 (2026-12-23)

A security sweep of sign-in, and less for pages to do and load. Passkeys follow the
browsers' current guidance: offered in autofill, and kept in step with the
password manager.

- New: the password and emailed-link sign-in pages offer saved passkeys in
  the email field's autofill (`autocomplete="username webauthn"`). Turning
  down the passkey button's prompt leaves them in the autofill.
- New: the password manager is kept in step with the account, where the
  browser has the Signal API (Chrome, Safari). The account page tells it
  which passkeys the account still has, so one removed there (or by a reset
  of sign-in security) stops being offered, and the account's current email
  and name. A passkey the server refuses as it's added, or on a sign-up form
  that's turned down, is forgotten straight away.
- Changed: signing in with a passkey the account no longer has answers
  `404` instead of `422` (same message), so the browser can forget it.
- Changed: the browser side asks `PublicKeyCredential.getClientCapabilities()`
  what it can do, and lets the browser read and write the WebAuthn JSON
  itself (`parseCreationOptionsFromJSON`, `parseRequestOptionsFromJSON`,
  `toJSON()`). Older browsers keep the earlier checks and converters, so
  nothing new needs installing.
- Changed: every page with a token, code, secret or recovery code, and all of
  the gem's account pages, is sent `no-store`, so neither the browser nor
  anything between keeps a copy. The two-step setup and recovery code pages
  also stay out of Turbo's page cache, through the layout's `yield :head`.
- Changed: `require_setup` no longer asks whether there are any accounts when
  somebody is signed in: one database query fewer on every signed-in page.
- Changed: signing out sends `Clear-Site-Data: "cache"`, so photos and pages
  the browser kept go with it. An app that sent it itself can stop.
- Security: a new password cancels an email change that's waiting to be
  confirmed. Someone who had got into an account could ask for one, and still
  finish it after being shut out. Links already sent stop working once.
- Security: a session that began setting up two-step verification can't
  replace the authenticator that has been turned on since.
- Security: the sign-in forms no longer give away which addresses have an
  account, through the size of the session cookie (emailed links) or how long
  a wrong password takes (accounts with two-step on, or without a password).
- Security: rate limits on passwords, codes and emails count an IPv6 network
  (/64), not each address in it, and on the account page they count the account.
- Security: a recovery code can't be used by two requests at the same moment.
- Security: `Clear-Site-Data` is also sent when the session had already ended,
  and when a sign-in link takes over from someone else, whose session is
  emptied too.
- New: `registerHearthAuthOnDemand` (`hearth_auth/on_demand`) fetches the
  passkey controllers only on pages that have one. `registerHearthAuth` is
  unchanged. See "JavaScript" in the README.

## 0.3.3 (2026-12-17)

Turning on two-step verification takes one click and shows the recovery codes,
and password managers keep sign-in codes to sign-in.

- Fixed: "Turn on" on the two-step setup page seemed to do nothing on the
  first click. Two-step was in fact turned on, but the recovery codes page
  came back as the form's direct response, and Turbo only shows a form's
  response when it redirects. A second click then went to the account page,
  so the recovery codes were never shown. "New recovery codes" had the same
  problem. Both now redirect to `GET /account/recovery_codes`, which shows
  the codes once (they're kept in the session only until then).
  Anyone who turned on two-step before this should make new recovery codes
  from the account page.
- Fixed: password managers offered to fill in the sign-in code on the
  account page, where the "Current code" field confirms new recovery codes
  or turning two-step off. That field is now `autocomplete="off"` and
  carries the opt-outs 1Password, LastPass, Bitwarden and Dashlane look for.
  The sign-in code field still asks for a `one-time-code`.

## 0.3.2 (2026-12-11)

The passkey option stays put, passkeys say how they unlock on the device in
hand, and Devise's emails speak Hearth.

- Fixed: the passkey option disappeared from the sign-in page after
  "Email me a sign-in link", then "Other ways to sign in". Hearth apps morph
  a fresh page into Turbo's cached preview, which put back the button's
  `hidden` without running the passkey script again. The passkey scripts
  (sign-in, sign-up and "Add a passkey") now re-apply what they show after
  every Turbo render.
- Devise's emails are the gem's own, in Hearth's words:
  `HearthAuth::DeviseMailer` (set as `Devise.mailer`) sends the password
  reset, "your email has changed" and "your password has changed". It's a
  subclass of the app's mailer (`config.parent_mailer`), so these now come
  from the app's address in its mail layout; before, Devise sent them from
  its `mailer_sender` (`no-reply@localhost` in the Hearth apps) without a
  layout. Words: `hearth_auth.devise_mailer.*`. The reset link uses
  `config.url_options`, like the gem's other emails.

- Passkeys say how they unlock on the device in hand, under the word
  "passkey": "Use Face ID or Touch ID" on an iPhone or iPad, "Use Windows
  Hello" on Windows, and so on, or "Use the passkey on your phone or in
  your password manager" on a computer that can't keep one. It's on the
  sign-in button, the sign-up choice and "Add a passkey". The server shows
  a general hint; a new `passkey-hint` Stimulus controller (registered by
  `registerHearthAuth`) picks the device's from `hearth_auth.passkey_hints`.
  Use it elsewhere with the `hearth_auth_passkey_hint` helper.
  `hearth_auth.signup.choice_passkey_hint` is gone.

Apps can delete `app/views/users/mailer/`: it isn't used any more. Apps
that register the gem's controllers one by one, not with
`registerHearthAuth`, should add `passkey-hint`. No database change.

## 0.3.1 (2026-12-11)

New people can sign up to sign in with emailed links only (no password,
no passkey), everyone can change their email, and the account page's
sections line up.

- Sign-up forms ask "How you'll sign in": a passkey (the default where it
  works), "A link we email you", or a password. The emailed-link choice
  shows on the join page while email sign-in is offered, never on setup
  (`offer_email_only_signup?`, a controller hook).
- `HearthAuth::Signup#attach_signup_credentials` replaces
  `attach_signup_passkey` in the gem's controllers (the old method is
  still there).
- `User#sign_in_methods_count` counts emailed links while they're offered,
  so a last passkey can be removed.
- The account page's password section tells email-only people they don't
  need one.
- Changing email: a new `hearth_auth/account/email` section (also in
  `_security`), `PATCH /account/email` (`account_email_path`). While email
  works, the new address gets a link to confirm it
  (`/users/email_change`, `config.email_change_ttl`, a day); without
  email it changes straight away. The current password is asked for if
  there is one, and the old address is told.
- The account sections are one card each (passkeys listed inside theirs,
  two-step's "Turn on" in one too) and set no width: the account page
  does. Wrap them in `.account-page { max-width: 40rem; }` or similar.

**Breaking.**

- Apps with their own email change must remove its `account/email` route
  (the gem draws `account_email` now), and should drop their controller
  and `User#change_email` for the gem's section.
- Apps that override `hearth_auth/signup/_credentials` or `_submit` should
  copy the gem's new versions: the "Use a password instead" button is gone.
- The account cards grow to the page's width: give the account page one.

No database change.

## 0.3.0 (2026-12-10)

First-run setup and invitation links move into the gem, so an app keeps
only what's its own: the group people join and its sign-up fields. The
sign-in page becomes a choice of passkey, emailed link or password.

Coming from 0.1.0? 0.2.0 was never released on its own, so read its entry
below too: it adds the `sign_in_links` table.

- `/setup`: makes the first (admin) account with a passkey or password.
  Outside development it asks first for a setup code, printed at boot and
  by `bin/rails setup:code` (`HearthAuth::SetupCode`,
  `config.setup_code_required`).
- `HearthAuth::SetupGate`: include it in ApplicationController to send
  every page to `/setup` until the first account exists.
- `/invitations/:token`: joining as someone new, accepting while signed in,
  or signing in first. `accept` is new for apps that didn't have it.
- `HearthAuth::SetupController` and `HearthAuth::InvitationsController`
  take hooks from an app's subclass (`after_first_account`, `join_group`,
  `prepare_invited_user`...). Point routes at them with
  `hearth_auth_routes controllers: { setup: "setup", invitations: "invitations" }`.
- `config.signup_fields`: what the sign-up forms may set besides email and
  password. `HearthAuth::Signup#signup_params` permits them.
- Sign-up form partials to override: `hearth_auth/signup/_name_fields`,
  `_profile_fields`, `hearth_auth/setup/_group_fields`, `_after_form`,
  `hearth_auth/invitations/_intro`, `_group_fields`.
- Passkeys made at sign-up are labeled with `full_name` when the User has one.
- The sign-in page offers the ways to sign in, one tap each: a passkey, an
  emailed link, then a password. The password form moved to
  `/users/sign_in/password` (`user_password_sign_in_path`); a wrong
  password shows it again. Passkey autofill in an email field is now opt-in
  (`data-passkey-login-autofill-value="true"`).
- `hearth_auth.css`: the gem's own styles for the sign-in, passkey and
  two-step pages, moved out of Hearth's stylesheet. Load it after the app's:
  `stylesheet_link_tag "hearth_auth"`, in a tag of its own after `:app`.

**Breaking.**

- `hearth_auth_routes` now draws `setup` and `invitations/:token` routes.
  Apps that draw their own should remove them, or pass `setup: false` /
  `invitations: false`.
- Apps that override `hearth_auth/sessions/new` should move their password
  form to `hearth_auth/sessions/password`.
- Load `hearth_auth.css` in the layout, or the sign-in, passkey and
  two-step pages lose their styles.

No database change since 0.2.0.

## 0.2.0 (not released on its own; part of 0.3.0)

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
