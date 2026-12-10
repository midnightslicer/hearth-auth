require_relative "lib/hearth_auth/version"

Gem::Specification.new do |spec|
  spec.name        = "hearth_auth"
  spec.version     = HearthAuth::VERSION
  spec.authors     = [ "Dylan Harris" ]
  spec.summary     = "Sign-in for Hearth apps: passwords, passkeys, email sign-in links, two-step verification, setup and invitations."
  spec.description = "A Rails engine with the sign-in, sign-up, setup and account security code shared by " \
                     "Hearth apps (Wishlists, Whereabouts, Wherewithal): Devise passwords, passkeys on OpenSSL, " \
                     "emailed sign-in links, TOTP two-step verification with recovery codes, first-run setup " \
                     "and single-use invitation links."
  spec.homepage    = "https://github.com/midnightslicer/hearth-auth"
  spec.license     = "MIT"
  spec.required_ruby_version = ">= 3.3"

  spec.metadata["source_code_uri"] = spec.homepage
  spec.metadata["changelog_uri"] = "#{spec.homepage}/blob/main/CHANGELOG.md"

  spec.files = Dir["{app,config,lib}/**/*", "LICENSE", "README.md", "CHANGELOG.md", "package.json"]

  spec.add_dependency "rails", ">= 8.0"
  spec.add_dependency "devise", ">= 4.9"
end
