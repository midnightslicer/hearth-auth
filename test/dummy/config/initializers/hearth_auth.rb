HearthAuth.configure do |config|
  config.app_name = "Dummy"
  config.account_parent_controller = "Account::BaseController"
  config.signup_fields = [ :display_name, :color ]
end
