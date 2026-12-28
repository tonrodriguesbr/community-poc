require "test_helper"

class Identity::OnboardingTest < ActiveSupport::TestCase
  test "goes through the steps in order, and has nothing after the last" do
    assert_equal "apresentacao", Identity::Onboarding.first_step
    assert_equal "assuntos", Identity::Onboarding.step_after("apresentacao")
    assert_equal "tempo", Identity::Onboarding.step_after("assuntos")
    assert_nil Identity::Onboarding.step_after("tempo")
  end
end
