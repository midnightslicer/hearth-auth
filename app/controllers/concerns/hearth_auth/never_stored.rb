module HearthAuth
  # For pages that show or carry a secret (a link's token, a sign-in code, a
  # two-step key, recovery codes): `Cache-Control: no-store`, so no browser,
  # proxy or CDN keeps a copy. Runs first, so redirects and errors have it too.
  module NeverStored
    extend ActiveSupport::Concern

    included do
      prepend_before_action :no_store
    end
  end
end
