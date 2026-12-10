module HearthAuth
  # The last step of a password or sign-in link sign-in. People with two-step
  # verification on go on to HearthAuth::TwoFactorController and aren't
  # signed in until their code is accepted. (Passkeys skip this: a passkey is
  # already two factors.)
  module FinishesSignIn
    extend ActiveSupport::Concern

    private

    def remember_me_param(value)
      ActiveModel::Type::Boolean.new.cast(value) || false
    end

    def continue_to_two_factor(user, remember:)
      session[:two_factor] = { "user_id" => user.id, "remember" => remember, "at" => Time.current.to_i }
      redirect_to user_two_factor_path, status: :see_other
    end

    # Signs the person in, or sends them on to the two-step code.
    def finish_sign_in(user, remember:, notice: nil)
      return continue_to_two_factor(user, remember: remember) if user.two_factor_enabled?

      user.remember_me = remember
      sign_in(:user, user)
      redirect_to after_sign_in_path_for(user), notice: notice, status: :see_other
    end
  end
end
