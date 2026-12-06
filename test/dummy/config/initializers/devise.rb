# Only what an app must set itself; the rest are Hearth Auth's defaults.
Devise.setup do |config|
  require "devise/orm/active_record"
  config.mailer_sender = "no-reply@example.com"
  config.stretches = 1
end
