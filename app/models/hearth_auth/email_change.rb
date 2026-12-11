module HearthAuth
  # The account page's "Change email" form: a new address that's free and
  # differs from the current one, and the current password where the
  # account has one. HearthAuth::Account::EmailsController acts on it.
  class EmailChange
    include ActiveModel::Model
    include ActiveModel::Attributes

    attribute :email, :string
    attribute :current_password, :string
    attr_accessor :user

    validates :email, presence: true, format: { with: ->(_) { Devise.email_regexp }, allow_blank: true }
    validate :new_address
    validate :address_free
    validate :password_matches

    def self.model_name
      ActiveModel::Name.new(self, nil, "EmailChange")
    end

    def email=(value)
      super(value.to_s.strip.downcase.presence)
    end

    private

    def new_address
      errors.add(:email, :same_as_current, message: "is the one you already have") if email.present? && email == user.email.to_s.downcase
    end

    def address_free
      return if email.blank? || errors.include?(:email)

      errors.add(:email, :taken, message: "already has an account here") if user.class.where.not(id: user.id).exists?(email: email)
    end

    def password_matches
      return unless user.password_set?

      if current_password.blank?
        errors.add(:current_password, :blank)
      elsif !user.valid_password?(current_password)
        errors.add(:current_password, :invalid, message: "is incorrect")
      end
    end
  end
end
