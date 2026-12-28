require "test_helper"

class IdentityTest < ActiveSupport::TestCase
  setup do
    @ana = create_user("Ana", "ana@x.com")
    @bia = create_user("Bia", "bia@x.com")
  end

  test "brings the profiles asked for, without the accounts that do not exist" do
    create_user("Caio", "caio@x.com")

    assert_equal [ @ana.profile, @bia.profile ], Identity.profiles([ @bia.id, 0, @ana.id ]).sort_by(&:name)
    assert_empty Identity.profiles([])
  end

  test "finds the profile of an email, whatever the case" do
    assert_equal @ana.profile, Identity.profile_by_email(" ANA@x.com ")
    assert_nil Identity.profile_by_email("duda@x.com")
    assert_nil Identity.profile_by_email(nil)
  end

  private
    def create_user(name, email) = Identity::User.create!(name:, email:, password: "segredo-da-ana")
end
