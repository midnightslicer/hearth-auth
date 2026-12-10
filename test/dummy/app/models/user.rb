class User < ApplicationRecord
  include HearthAuth::Authenticatable

  has_many :memberships, dependent: :destroy
  has_many :groups, through: :memberships
end
