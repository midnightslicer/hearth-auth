require "rails"
require "active_model/railtie"
require "active_job/railtie"
require "active_record/railtie"
require "action_controller/railtie"
require "action_mailer/railtie"
require "action_view/railtie"
require "hearth_auth"

module Dummy
  class Application < Rails::Application
    config.load_defaults 8.0
    config.root = File.expand_path("..", __dir__)
    config.eager_load = false
    config.secret_key_base = "dummy-secret-key-base-for-tests-only"
    config.active_record.encryption.primary_key = "test-primary-key-0123456789abcdef"
    config.active_record.encryption.deterministic_key = "test-deterministic-key-0123456789"
    config.active_record.encryption.key_derivation_salt = "test-key-derivation-salt-01234567"
    config.action_mailer.default_url_options = { host: "www.example.com" }
    config.action_mailer.delivery_method = :test
    config.active_job.queue_adapter = :test
    config.cache_store = :memory_store
    config.hosts.clear
    config.logger = Logger.new(nil)
  end
end
