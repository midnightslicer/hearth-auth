require "test_helper"

class InvitableTest < ActiveSupport::TestCase
  setup do
    @group = Group.create!(name: "The Smiths")
  end

  test "stores only a digest of the link's token" do
    invitation = Invitation.create!(group: @group, email: " Sam@Example.com ")
    assert invitation.raw_token.present?
    assert_not_equal invitation.raw_token, invitation.token
    assert_equal invitation, Invitation.find_by_raw_token(invitation.raw_token)
    assert_nil Invitation.find_by_raw_token(invitation.token)
    assert_equal "sam@example.com", invitation.email
  end

  test "expires after the configured time" do
    invitation = Invitation.create!(group: @group)
    assert_in_delta HearthAuth.config.invitation_ttl.from_now, invitation.expires_at, 5
    assert invitation.pending?
    travel HearthAuth.config.invitation_ttl + 1.minute do
      assert invitation.expired?
      assert_not invitation.accept!
    end
  end

  test "works once" do
    invitation = Invitation.create!(group: @group)
    assert invitation.accept!
    assert_equal "accepted", invitation.status
    assert_not Invitation.find(invitation.id).accept!
  end

  test "a new token stops the old link working" do
    invitation = Invitation.create!(group: @group)
    old = invitation.raw_token
    fresh = invitation.rotate_token!
    assert_nil Invitation.find_by_raw_token(old)
    assert_equal invitation, Invitation.find_by_raw_token(fresh)
  end

  test "the group comes from invitation_group" do
    assert_equal @group, Invitation.new(group: @group).group
  end
end
