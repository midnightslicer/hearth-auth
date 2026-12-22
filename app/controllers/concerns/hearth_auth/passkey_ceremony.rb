module HearthAuth
  # The server half of a passkey ceremony, shared by sign-in, the account
  # page and sign-up. Include it in any controller of yours that registers
  # passkeys (HearthAuth::Signup already does).
  module PasskeyCeremony
    extend ActiveSupport::Concern

    # Ceremony state lives in the session for a few minutes: the challenge
    # the browser must sign, plus anything else the ceremony needs.
    CEREMONY_TTL = 5.minutes

    private

    # The relying party is whatever origin the person is actually on, which
    # is also what their browser will bind the passkey to.
    def relying_party
      WebAuthn::RelyingParty.new(id: WebAuthn.rp_id(request), origin: request.base_url, name: HearthAuth.app_name)
    end

    def start_ceremony(key, **data)
      challenge = WebAuthn::RelyingParty.challenge
      session[key] = data.transform_keys(&:to_s).merge("challenge" => challenge, "at" => Time.current.to_i)
      challenge
    end

    def finish_ceremony(key)
      state = session.delete(key)
      raise WebAuthn::Error, "passkey request expired; please try again" unless state.is_a?(Hash) &&
        Time.at(state["at"].to_i) > CEREMONY_TTL.ago
      state
    end

    # The credential arrives either as a JSON body field or, from a regular
    # form post, as a JSON string in a hidden field.
    def credential_param(key = :credential)
      value = params[key]
      credential =
        if value.is_a?(String) then JSON.parse(value)
        elsif value.respond_to?(:to_unsafe_h) then value.to_unsafe_h
        end
      raise WebAuthn::Error, "missing passkey response" unless credential.is_a?(Hash)

      credential
    rescue JSON::ParserError
      raise WebAuthn::Error, "malformed passkey response"
    end

    def render_json_error(message, status: :unprocessable_content)
      render json: { error: message }, status: status
    end

    def rate_limited_json
      render_json_error(I18n.t("hearth_auth.rate_limited.short"), status: :too_many_requests)
    end
  end
end
