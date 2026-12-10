ENV["RAILS_ENV"] = "test"
require_relative "dummy/config/environment"
require "rails/test_help"
require "erb"
require "hearth_auth/test_helpers"

# The dummy app's tables, then the gem's own install migration on top, so
# the migration a new app runs is the one under test.
ActiveRecord::Migration.verbose = false
load File.expand_path("dummy/db/schema.rb", __dir__)
template = File.read(File.expand_path("../lib/generators/hearth_auth/install/templates/migration.rb.tt", __dir__))
eval(ERB.new(template).result_with_hash(migration_version: "[#{ActiveRecord::VERSION::STRING.to_f}]")) # rubocop:disable Security/Eval
HearthAuthInstall.migrate(:up)

module ActiveSupport
  class TestCase
    include ActiveJob::TestHelper

    # Rate limits count in the cache; each test starts from zero.
    setup { Rails.cache.clear }

    def create_user(email: "member@example.com", password: "password", **attributes)
      User.create!(email: email, password: password, display_name: "Member", **attributes)
    end
  end
end

class ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers
  include HearthAuth::Test::IntegrationHelpers
end

FakeAuthenticator = HearthAuth::Test::FakeAuthenticator
