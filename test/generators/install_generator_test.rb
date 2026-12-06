require "test_helper"
require "generators/hearth_auth/install/install_generator"

class InstallGeneratorTest < Rails::Generators::TestCase
  tests HearthAuth::Generators::InstallGenerator
  destination File.expand_path("../../tmp/generator", __dir__)

  setup do
    prepare_destination
    FileUtils.mkdir_p(File.join(destination_root, "config"))
    File.write(File.join(destination_root, "config/routes.rb"), "Rails.application.routes.draw do\nend\n")
  end

  test "writes the initializer, the migration and the routes" do
    run_generator
    assert_file "config/initializers/hearth_auth.rb", /HearthAuth.configure/
    assert_migration "db/migrate/hearth_auth_install.rb", /create_table :passkeys/
    assert_file "config/routes.rb", /hearth_auth_routes/
  end

  test "leaves an existing devise_for alone" do
    File.write(File.join(destination_root, "config/routes.rb"), "Rails.application.routes.draw do\n  devise_for :users\nend\n")
    run_generator
    assert_file "config/routes.rb" do |routes|
      assert_no_match(/hearth_auth_routes/, routes)
    end
  end
end
