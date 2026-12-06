class User < ApplicationRecord
  include HearthAuth::Authenticatable
end
