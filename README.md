# Hearth Auth

Sign-in for Hearth apps, as a Rails engine. It's the sign-in, sign-up,
setup and account security code that
[Wishlists](https://github.com/midnightslicer/wishlists),
[Whereabouts](https://github.com/midnightslicer/whereabouts) and
[Wherewithal](https://github.com/midnightslicer/wherewithal) each used to
carry a copy of. Fix it here, and every app gets the fix with `bundle update`.

What you get:

- **A sign-in page** that offers each way to sign in, one tap each: a
  passkey (straight to the device's prompt), an emailed link, or a password
  (its own page).
- **Password sign-in** on Devise, rate limited, with "Keep me signed in on this device".
- **Passkeys**: sign in with one tap, add and rename them on the account
  page, sign up with one instead of a password. The password and emailed-link
  pages also offer saved passkeys in the email field's autofill. Where the
  browser has the Signal API (Chrome, Safari), the password manager is kept in
  step with the account: removed passkeys stop being offered, and it shows
  the current email and name.
  The server half is our own, on OpenSSL; there's no WebAuthn gem.
- **Sign in with email**: "Email me a sign-in link" sends a link that signs
  in with one tap, plus a six-digit code for when the email is read on a
  different device. No password or passkey to remember: people who join
  can choose to sign in this way only. An admin can also make a sign-in
  link to hand over by text, for servers without email.
- **Two-step verification**: authenticator-app codes (TOTP), an inline SVG QR
  code to set it up, ten single-use recovery codes.
- **Password reset** by email, or a link an admin hands over when the server
  can't send email.
- **First-run setup** (`/setup`): the first admin account, behind a setup
  code printed in the server log, and a gate that sends every page there
  until it's done.
- **Invitations**: single-use links that expire, stored only as a digest,
  emailed or shown for copying; and the pages for joining as someone new,
  someone signed in, or someone who has to sign in first.
- **Sign out everywhere** and an admin's **reset sign-in security** for a lost phone.
- Hearth's Devise settings (paranoid, no sign-in after a reset, remembered
  devices forgotten on sign-out) and Hearth wording ("Sign in", "Two-step
  verification", "Passkey").

The design (the `form-card`, `btn` and `flash-alert` classes and so on) comes
from the [Hearth design system](https://github.com/midnightslicer/hearth).
Its stylesheet must be loaded for the pages to look right, and the gem's own
`hearth_auth.css` after it (see [Stylesheet](#6-stylesheet)).

What stays in your app: the account page itself, whatever group people
join (a space, a household, a budget), and the fields your sign-up forms
ask for. The gem's setup and invitation controllers have hooks for these
(`after_first_account`, `join_group`...) that a small subclass fills in.

## Requirements

- Ruby 3.3+, Rails 8.0+, Devise 4.9+ (the gem depends on Devise)
- A `User` model with an `email`, and an account page at `account_root_path`
- Active Record encryption set up (`bin/rails db:encryption:init`), for the
  two-step secrets
- Stimulus, bundled with esbuild (jsbundling-rails)
- Propshaft, for the gem's stylesheet

## Install

### 1. Add the gem

```ruby
# Gemfile
gem "hearth_auth", github: "midnightslicer/hearth-auth", tag: "v0.3.0"
```

```sh
bundle install
bin/rails generate devise:install   # skip if the app already has config/initializers/devise.rb
bin/rails generate hearth_auth:install
bin/rails db:migrate
```

`hearth_auth:install` writes `config/initializers/hearth_auth.rb`, a
migration, and `hearth_auth_routes` in `config/routes.rb`. The migration only
adds what's missing, so it's safe to run in an app that already has these
columns.

### 2. The User model

```ruby
class User < ApplicationRecord
  include HearthAuth::Authenticatable   # calls `devise` for you; remove your own `devise` line
end
```

This sets up Devise with `database_authenticatable`, `recoverable`,
`rememberable` and `validatable`. There's no `registerable`: accounts come
only from setup and invitations. It also adds `has_many :passkeys`, the
two-step methods (`two_factor_enabled?`, `verify_second_factor!`...),
`sign_out_everywhere!`, `reset_sign_in_security!`,
`generate_password_reset_token!` and `password_set?`.

Passkeys are labeled with the User's `full_name` if it has one, else its
`display_name`, else the email.

### 3. Routes

```ruby
Rails.application.routes.draw do
  hearth_auth_routes   # instead of devise_for :users

  namespace :account do
    root to: "profiles#show"   # your account page
  end
end
```

`hearth_auth_routes` draws:

- sign-in (`/users/...`): the sign-in options at `/users/sign_in`, the
  password form at `/users/sign_in/password`, password reset, the two-step
  step, passkey sign-in and email sign-in;
- first-run setup (`/setup`) and invitation links (`/invitations/:token`);
- the account security actions (`/account/password`, `/account/passkeys`,
  `/account/two_factor`, `/account/recovery_codes`).

The paths and route names are the ones the apps used before the gem. Pass
`controllers: { setup: "setup", invitations: "invitations" }` to use your
own subclasses (see [setup](#8-first-run-setup) and
[invitations](#9-invitations)), `setup: false` or `invitations: false` to
leave either out, and `account: false` to leave out the account actions.

### 4. Configure

`config/initializers/hearth_auth.rb`. Every setting is optional:

```ruby
HearthAuth.configure do |config|
  config.app_name = -> { AppSettings.app_name }                    # passkey site name, authenticator label, email subjects
  config.email_enabled = -> { AppSettings.smtp_configured? }       # otherwise pages say to ask an admin
  config.url_options = -> { AppSettings.url_options }              # host for links in emails, never the Host header
  config.account_parent_controller = "Account::BaseController"     # share its filters with the security pages
  config.account_template = "account/profiles/show"                # re-rendered when a password change fails
  config.skip_before_password_sign_in = [ :set_current_context ]   # filters that call current_user
  config.email_sign_in = true                                      # "Email me a sign-in link" (needs email_enabled)
  config.email_sign_in_ttl = 20.minutes                            # how long an emailed link and code work
  config.handed_sign_in_link_ttl = 1.day                           # how long an admin's handed-over link works
  config.signup_fields = [ :display_name ]                         # what setup and join forms may set (see Sign-up forms)
  config.setup_code_required = -> { !Rails.env.development? }      # /setup asks for the code from the server log
  config.email_change_ttl = 1.day                                  # how long the link that confirms a new email works
  config.invitation_ttl = 7.days
  config.recovery_code_count = 10
end
```

`skip_before_password_sign_in` matters. If any `before_action` calls
`current_user` before the password check, Devise signs the person in, and
two-step verification is skipped. List those filters here.

To try emailed sign-in links and invitations in development without SMTP,
count email as set up there, where letter_opener (or similar) catches it:
`config.email_enabled = -> { AppSettings.smtp_configured? || Rails.env.development? }`.

When a password change fails, the gem calls your account controller's
`load_account_page` (if there is one), puts the failed user in `@user`, and
renders `account_template` so the errors show next to the form.

### Sign in with email

For people who find passwords and passkeys hard. "Email me a sign-in link"
on the sign-in page asks for an email address and sends it this:

- a **Sign in** button. It opens a page with one more **Sign in** button,
  because some email services open every link in a message to scan it, and
  that would use up a single-use link before the person saw it;
- a **six-digit code**, for reading email on a phone while signing in on a
  tablet or computer. Codes only work in the browser that asked for them,
  and each can be guessed five times.

Links and codes work once, for `email_sign_in_ttl`. Up to three can be live
at once, so a second or third email still works if the first was slow to
arrive; signing in with any of them uses up the rest. Two-step verification,
if on, is still asked for. The pages say the same thing whether or not an
email has an account. "Sign out everywhere", resetting sign-in security and
changing email all cancel unused links.

It's only offered while `email_enabled` is true. Without email, an admin can
make a link to text or hand over, like a password reset link:

```ruby
token = user.generate_sign_in_link_token!          # works once, for handed_sign_in_link_ttl
user_sign_in_link_url(token: token, **HearthAuth.url_options)
```

Forms anyone can reach (sign-in links, password reset) never email an
address without an account, so bots and typos don't cost you any email.
Only invitations and email-change confirmations, which a signed-in person
asks for, go to new addresses.

### 5. The account page

Render the security sections (email, passkeys, password, two-step) in your
page:

```erb
<%= render "hearth_auth/account/security", user: @user %>
```

Or render `hearth_auth/account/email`, `.../passkeys`, `.../password` and
`.../two_factor` one at a time, in any order.

The sections set no width of their own: each is a heading, a line of intro
and one card, all as wide as the page gives them. Set the width on your
account page, around the sections and anything of your own beside them:

```erb
<div class="account-page"> ... </div>
```
```css
.account-page { max-width: 40rem; }
```

**Changing email.** The email section asks for the new address, and for the
current password if the account has one. While `email_enabled` is true, the
new address gets a link (`email_change_ttl`, a day) and the email changes
only when it's opened, so a typo or someone else at the keyboard can't move
the account to an address its owner doesn't read. The link is signed, not
stored: changing email again or "sign out everywhere" stops it working.
Without email, the change is immediate. Either way the old address is told
(when email works) and unused sign-in links stop working.

### 6. Stylesheet

The sign-in options, passkey and two-step pages have a few styles of their
own, in the gem's `hearth_auth.css` (Propshaft finds it in the gem). Load it
after your Hearth stylesheet, in `app/views/layouts/application.html.erb`:

```erb
<%= stylesheet_link_tag :app, "data-turbo-track": "reload" %>
<%= stylesheet_link_tag "hearth_auth", "data-turbo-track": "reload" %>
```

(A tag of its own: Propshaft's `:app` ignores any other names in the same tag.)

### 7. JavaScript

The four passkey Stimulus controllers ship in the gem. Point esbuild at the
gem in `package.json`:

```json
"build": "NODE_PATH=\"$(bundle info --path hearth_auth)/app/javascript:$PWD/node_modules\" esbuild app/javascript/*.* --bundle --minify --sourcemap --format=esm --outdir=app/assets/builds --public-path=/assets"
```

Then register them in `app/javascript/controllers/index.js`:

```js
import { registerHearthAuth } from "hearth_auth"
registerHearthAuth(application)   // passkey-login, passkey-register, passkey-signup, passkey-hint
```

The `$PWD/node_modules` part lets the gem's files find your app's
`@hotwired/stimulus`, so it's bundled only once. Because the path comes from
Bundler, the JavaScript is always the version in `Gemfile.lock`, and there's
no npm package to keep in step.

They're about 9 KB (3 KB gzipped), and only the sign-in, sign-up and account
pages use them. To have those pages fetch them and the rest go without, have
esbuild split the bundle by adding this to the build command

```
--splitting --chunk-names=[name]-[hash].digested
```

(`.digested` tells Propshaft the name already carries its digest), and register
them this way instead:

```js
import { registerHearthAuthOnDemand } from "hearth_auth/on_demand"
registerHearthAuthOnDemand(application)
```

Without `--splitting` it works the same but saves nothing. If your app already
fetches controllers in groups of its own, call `registerHearthAuth` in one of
those and leave this out.

### 8. First-run setup

`hearth_auth_routes` draws `/setup`: one page that makes the first (admin)
account, with a passkey or a password. Turn on the gate that sends every
page there until that account exists:

```ruby
class ApplicationController < ActionController::Base
  include HearthAuth::SetupGate   # before_action :require_setup
end
```

Outside development, the page first asks for a setup code, so whoever finds
a fresh server first can't claim it. The code is printed in the server's
output at boot and by `bin/rails setup:code`. `/setup?code=...` skips
typing it.

The gem's setup makes the account and sets `admin` if the User has it. To
make a group along with it (a household, a budget), subclass the controller
and fill in the hooks you need:

```ruby
# config/routes.rb
hearth_auth_routes controllers: { setup: "setup", invitations: "invitations" }
post "setup/restore", to: "setup#restore", as: :setup_restore   # your own extra actions

# app/controllers/setup_controller.rb
class SetupController < HearthAuth::SetupController
  private

  def new_signup_user(attributes = {})          # the form's defaults
    User.new({ color: User.suggested_color }.merge(attributes))
  end

  def prepare_first_account(user)               # before it's validated
    super                                       # admin = true
    user.organizer = true
  end

  def after_first_account(user)                 # after it's saved, same transaction
    household = Household.new(name: params[:household_name].to_s.strip.presence || "Home")
    return false unless household.save          # false (with an error on user) undoes it all
    user.household_memberships.create!(household: household)
  end

  def after_setup_path = root_path
end
```

Its page is `hearth_auth/setup/show`. Put the group's field in
`app/views/hearth_auth/setup/_group_fields.html.erb` (at the top of the
form) and anything under the form, like a backup restore, in
`_after_form.html.erb`. The heading, intro and notice are the
`hearth_auth.setup` locale keys.

### 9. Invitations

`hearth_auth_routes` also draws the invitation links
(`/invitations/:token`, `.../join`, `.../accept`, `.../passkey_options`).
The gem handles each case:

- someone new makes an account (a passkey, emailed links only, or a
  password) and joins;
- someone signed in confirms and joins, if the invitation is open or sent
  to their address;
- someone who already has an account is sent to sign in, and brought back;
- a used, expired or unknown link gets a page that says so.

The model:

```ruby
class Invitation < ApplicationRecord
  include HearthAuth::Invitable
  invitation_group :space   # or :household: what people join; pages and emails use its `name`
end
```

This gives you token digests, expiry, `accept!` (single use, even if two
joins arrive at once), `rotate_token!`, `pending?`, `status`,
`existing_user` and `open_link?`. It needs the columns `token`, `email`,
`note`, `invited_by_id`, `expires_at`, `accepted_at` and the group's foreign
key. The group can be optional: an invitation without one is "to the app",
and your `join_group` can make a new group.

The controller subclass says how someone joins:

```ruby
class InvitationsController < HearthAuth::InvitationsController
  private

  def find_invitation(raw_token)        # preload what your pages show
    Invitation.includes(:household, :invited_by).find_by_raw_token(raw_token)
  end

  def prepare_invited_user(user)        # new accounts, before validation
    user.space = @invitation.space
  end

  def join_group(user)                  # same transaction as accepting; false undoes it
    HouseholdMembership.find_or_create_by!(user: user, household: @invitation.household)
  end

  def after_join(user)                  # after it worked
    session[:current_household_id] = @invitation.household_id
  end

  def accept_signed_in? = false         # one group per account: signed-in people are asked to sign out
  def after_join_path(user) = root_path
  def join_notice(user) = "Welcome to #{@invitation.household.name}!"
end
```

Its pages are `hearth_auth/invitations/show` (the join form), `accept`,
`sign_in_first`, `signed_in` and `invalid`. Override `_intro.html.erb` to
say what your app is for, and `_group_fields.html.erb` for fields on the
join and accept forms. The words are the `hearth_auth.invitations` locale keys.

### Sign-up forms

Setup and the join page share their account fields. The gem asks for a
name (`display_name`), email, and how the person will sign in:

- **a passkey**, the default where the browser can make one;
- **a link we email you**, with no password or passkey at all. Offered on
  the join page while email sign-in is (`email_enabled` and
  `email_sign_in`). Never on setup: if the first admin could only sign in
  by email, a broken mail setting would leave nobody able to make them a
  link. A controller's `offer_email_only_signup?` hook (true, false on
  setup) changes that;
- **a password**.

People can add a passkey or password later on the account page. While
email sign-in is offered, it counts as a way to sign in, so someone can
remove their last passkey.

For other fields, list them and override the partials:

```ruby
config.signup_fields = [ :first_name, :last_name, :color ]
```

- `app/views/hearth_auth/signup/_name_fields.html.erb`: before the email
  (first and last name, say)
- `app/views/hearth_auth/signup/_profile_fields.html.erb`: after the
  password (a color picker, say)

Both get `form`. Passkeys are labeled with the User's `full_name`, else
`display_name`, else the email.

### Making and sending invitations

To make and send invitations, include `HearthAuth::SendsInvitations` in the
controller and call `issue_invitation(invitation)` or
`reissue_invitation(invitation)`. If email is set up, the invitation is
emailed with `HearthAuth::InvitationMailer`. Either way the link is put in
`flash[:invite_link]` for copying, and `flash[:notice]` says what happened.

To build a join flow of your own instead, `HearthAuth::Signup` has the
sign-up parts: `render_signup_passkey_options(user)`,
`attach_signup_credentials(user)` (a passkey, emailed links only or a
password, from the form's `sign_in_with`), `email_only_signup?` and
`signup_params`. Draw routes with
`invitations: false` (or `setup: false`).

### 10. Tests in your app

```ruby
# test/test_helper.rb
require "hearth_auth/test_helpers"

class ActionDispatch::IntegrationTest
  include HearthAuth::Test::IntegrationHelpers   # new_authenticator, register_passkey, sign_in_with_passkey
end
```

`HearthAuth::Test::FakeAuthenticator` is a software passkey: a real key pair
that produces the same JSON a browser sends.

## Moving an existing app over (Wishlists, Whereabouts, Wherewithal)

The gem reads and writes the same tables, columns, session keys and digests
the apps already use. Passkeys, two-step secrets, recovery codes, sessions
and remembered devices all keep working, and nobody has to sign in again.

1. Add the gem and run `bin/rails generate hearth_auth:install`. In these
   apps the migration it writes only adds the `sign_in_links` table (for
   emailed sign-in links); everything else is already there.
2. `config/routes.rb`: replace `devise_for :users ...`, the four
   `users/two_factor` and `users/passkey` routes, and the setup and
   `invitations/:token` routes with
   `hearth_auth_routes controllers: { setup: "setup", invitations: "invitations" }`.
   Keep `setup/restore`. In `namespace :account`, delete the `password`,
   `passkeys`, `two_factor` and `recovery_codes` lines and keep `root` and
   `profile`.
3. `User`: replace the `devise` line with `include HearthAuth::Authenticatable`.
   Delete what the gem now provides: `RECOVERY_CODE_COUNT`, `encrypts
   :otp_secret`, `serialize :otp_recovery_codes`, `has_many :passkeys`,
   `signing_up_with_passkey`, the `forget_remembered_devices` callback, and
   every method from `password_set?` and `sign_in_methods_count` to
   `recovery_digest`. Delete `change_email` too, along with
   `Account::EmailsController`, its `account/email` route and the email
   section of the account page: the gem's email section replaces them.
4. `Invitation`: `include HearthAuth::Invitable` plus `invitation_group :space`
   or `:household`. Delete the token, expiry and accept methods. Keep app
   rules, such as Wishlists' `email_not_taken`.
5. Delete the copies:
   - `lib/totp.rb`, `lib/qr_code.rb`, `lib/web_authn.rb` and `lib/web_authn/`
   - `app/models/passkey.rb`
   - `app/controllers/users/`, plus `account/passkeys_controller.rb`,
     `passwords_controller.rb`, `two_factor_controller.rb` and
     `recovery_codes_controller.rb` under `app/controllers/account/`
   - `app/controllers/concerns/account_signup.rb`
   - `app/views/users/`, `users/mailer/` included: the gem has its own
     Devise emails
   - `app/views/account/two_factor/`, `app/views/account/recovery_codes/`
     and `app/views/shared/_signup_credentials.html.erb`
   - `app/javascript/lib/webauthn.js` and `app/javascript/controllers/passkey_*`
   - `test/lib/{totp,qr_code,web_authn}_test.rb` and
     `test/support/fake_authenticator.rb`
6. `ApplicationController`: delete `relying_party`, `start_ceremony`,
   `finish_ceremony`, `credential_param`, `render_json_error` and
   `rate_limited_json` once nothing else uses them.
7. Setup and invitations: see [First-run setup](#8-first-run-setup) and
   [Invitations](#9-invitations).
   - `SetupController < HearthAuth::SetupController` and
     `InvitationsController < HearthAuth::InvitationsController`, keeping
     only the hooks (making the group, joining it) and `restore`.
   - `ApplicationController`: replace `before_action :require_setup` and
     its method with `include HearthAuth::SetupGate`.
   - Delete `app/views/setup/` and `app/views/invitations/`. Move the
     group's field, the restore card, the invitation intro and the name and
     color fields into the partials under `app/views/hearth_auth/`.
   - Delete `config/initializers/setup_code.rb`, `lib/tasks/setup.rake` and
     `AppSettings`' `setup_code`, `setup_code_required?` and
     `valid_setup_code?`.
   - Set `config.signup_fields` to what `signup_params` permitted.
   - Replace Wishlists' `SendsInvitations` with `HearthAuth::SendsInvitations`,
     and its `InvitationMailer` with the gem's: move its `invite` views to
     `app/views/hearth_auth/invitation_mailer/`.
8. The account page: replace its passkeys, password and two-step sections
   with `render "hearth_auth/account/security", user: @user`.
9. Rename what's left: `Totp` becomes `HearthAuth::Totp`, and `WebAuthn`
   becomes `HearthAuth::WebAuthn`. `Passkey` keeps its name.
10. `package.json` and `controllers/index.js`: see [JavaScript](#7-javascript).
    The layout: load the gem's stylesheet, and delete the sign-in, passkey
    and two-step rules from the app's copy of Hearth's (see
    [Stylesheet](#6-stylesheet)).
11. The wording each app had: put it in `config/locales/en.yml`, for example
    for Wishlists:

    ```yaml
    en:
      hearth_auth:
        sessions:
          no_account: "New here? Accounts are by invitation; ask your family's organizer for a link."
    ```

    and move the invitation email's app pitch (Wishlists' "keeps everyone's
    wishlists in one place", Whereabouts' "Get it on your phone") into
    `app/views/hearth_auth/invitation_mailer/_details.html.erb` and `.text.erb`.

## Changing things in one app

The engine isn't isolated, so the app always wins:

- **Words**: any key in [`config/locales/en.yml`](config/locales/en.yml),
  overridden in the app's own locale files.
- **A page or email**: copy it from `app/views/hearth_auth/` to the same path
  in the app and edit it. Remember that the copy then stops getting
  updates.
- **The invitation email**: override only `_details` to add the app's pitch,
  or `invite.html.erb` and `invite.text.erb` to replace it.
- **Devise's emails** (password reset, "your email has changed", "your
  password has changed"): the gem sends them with `HearthAuth::DeviseMailer`,
  a subclass of the app's own mailer, so they come from the app's address
  in its mail layout. Words are the `hearth_auth.devise_mailer` locale keys;
  whole emails are in `app/views/hearth_auth/devise_mailer/`. A
  `users/mailer/` folder in the app isn't used.
- **Devise settings**: the gem sets Hearth's defaults before the app's
  `config/initializers/devise.rb` runs, so anything set there wins.

## Updating

Each app pins a tag. To ship a change:

1. Change and test it here (`bundle exec rake test`), add it to
   `CHANGELOG.md`, bump `lib/hearth_auth/version.rb` and `package.json`.
2. Commit, then tag it (`git tag -a v0.3.1`) and push master and the tag.
3. Make a GitHub release from the tag, with the version's CHANGELOG entry
   as its notes (`gh release create v0.3.1 --notes-file ...`). Every
   version gets one: [AGENTS.md](AGENTS.md#releasing-a-version) has the
   steps.
4. In each app, change the tag in the `Gemfile`, run
   `bundle update hearth_auth` and the tests, then deploy. If a release
   needs a database change, its changelog entry gives the migration to add.

Versions follow semver. Before 1.0, a minor bump (0.x) may need changes in
the app; the changelog says what.

## Developing

```sh
bundle install
bundle exec rake test   # the gem's tests, against the dummy app in test/dummy
bundle exec rubocop
```

## Planned

- Invitation emails: a better email, and links that work across devices.
- Passkeys on Android, Windows and Linux: clearer prompts and errors than
  the iPhone-first flow has today, cross-device (QR) sign-in, and
  security keys.

## License

MIT. See [LICENSE](LICENSE).
