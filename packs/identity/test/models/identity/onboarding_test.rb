require "test_helper"

class Identity::OnboardingTest < ActiveSupport::TestCase
  test "goes through the steps in order, and has nothing after the last" do
    assert_equal "apresentacao", Identity::Onboarding.first_step
    assert_nil Identity::Onboarding.step_after("apresentacao")
  end
end
