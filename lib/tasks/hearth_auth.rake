namespace :setup do
  desc "Print the one-time code the /setup page asks for on a fresh install"
  task code: :environment do
    if HearthAuth::SetupCode.pending?
      puts HearthAuth::SetupCode.code
    else
      puts "Setup is already complete; sign in at /users/sign_in."
    end
  end
end
