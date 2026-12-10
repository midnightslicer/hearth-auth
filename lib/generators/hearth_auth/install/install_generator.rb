require "rails/generators"
require "rails/generators/active_record"

module HearthAuth
  module Generators
    # bin/rails generate hearth_auth:install
    #
    # Writes the initializer and a migration that adds what's missing (the
    # passkeys and sign_in_links tables, the sign-in columns on users). It
    # checks before adding anything, so it's safe in an app that already
    # has some of them, as the Hearth apps did before the gem.
    class InstallGenerator < Rails::Generators::Base
      include ActiveRecord::Generators::Migration

      source_root File.expand_path("templates", __dir__)

      def copy_initializer
        template "hearth_auth.rb", "config/initializers/hearth_auth.rb"
      end

      def copy_migration
        migration_template "migration.rb", "db/migrate/hearth_auth_install.rb"
      end

      def add_routes
        routes = File.read(File.join(destination_root, "config/routes.rb"))
        return if routes.include?("hearth_auth_routes")

        if routes.match?(/^\s*devise_for :users/)
          say_status :skip, "config/routes.rb has devise_for :users: replace it with hearth_auth_routes", :yellow
        else
          route "hearth_auth_routes"
        end
      end

      def show_next_steps
        say "\nNext: follow the rest of README.md (User model, setup gate, stylesheet, JavaScript, views).", :green
      end

      private

      def migration_version
        "[#{ActiveRecord::VERSION::STRING.to_f}]"
      end
    end
  end
end
