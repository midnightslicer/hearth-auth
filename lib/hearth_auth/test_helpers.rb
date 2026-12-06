require "hearth_auth"

module HearthAuth
  # For your app's tests. In test/test_helper.rb:
  #
  #   require "hearth_auth/test_helpers"
  #   class ActionDispatch::IntegrationTest
  #     include HearthAuth::Test::IntegrationHelpers
  #   end
  module Test
    autoload :FakeAuthenticator, "hearth_auth/test/fake_authenticator"

    module IntegrationHelpers
      # Integration requests go to http://www.example.com, so that's the
      # origin and RP ID a browser would use for passkeys there.
      PASSKEY_ORIGIN = "http://www.example.com".freeze

      # A software passkey: real key pair, same JSON a browser sends.
      def new_authenticator(**options)
        FakeAuthenticator.new(rp_id: URI(PASSKEY_ORIGIN).host, origin: PASSKEY_ORIGIN, **options)
      end

      # Adds a passkey to the signed-in account through the real endpoints.
      def register_passkey(authenticator = new_authenticator)
        post options_account_passkeys_path, as: :json
        assert_response :success
        post account_passkeys_path, params: { credential: authenticator.create(challenge: response.parsed_body["challenge"]) }, as: :json
        assert_response :success, response.body
        authenticator
      end

      def sign_in_with_passkey(authenticator)
        post user_passkey_options_path, as: :json
        assert_response :success
        authenticator.user_handle ||= WebAuthn::Base64Url.decode(Passkey.find_by!(external_id: authenticator.encoded_id).user.webauthn_id)
        post user_passkey_session_path, params: { credential: authenticator.get(challenge: response.parsed_body["challenge"]) }, as: :json
      end
    end
  end
end
