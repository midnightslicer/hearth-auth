class Invitation < ApplicationRecord
  include HearthAuth::Invitable
  invitation_group :group
end
