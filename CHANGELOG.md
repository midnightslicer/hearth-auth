# Changelog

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
