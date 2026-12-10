class Invitation < ApplicationRecord
  include HearthAuth::Invitable
  # Optional, like Wherewithal's: an invitation without a group starts one.
  belongs_to :group, optional: true
  invitation_group :group
end
