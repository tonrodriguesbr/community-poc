require "test_helper"

class Identity::SessionTest < ActiveSupport::TestCase
  setup do
    @user = Identity::User.create!(name: "Ana", email: "ana@x.com", password: "segredo-da-ana")
    @session = @user.sessions.create!
  end

  test "resumes the session of a person" do
    assert_equal @user.profile, Identity::Session.resume(@session.id).profile
  end

  test "resumes nothing without an id or after the session ended" do
    assert_nil Identity::Session.resume(nil)

    @session.destroy
    assert_nil Identity::Session.resume(@session.id)
  end

  test "ending one session keeps the one in another browser" do
    other = @user.sessions.create!
    @session.destroy

    assert_equal other, Identity::Session.resume(other.id)
  end

  test "lasts 6 days without use, but not 8" do
    travel(6.days) { assert Identity::Session.active.exists?(@session.id) }
    travel(8.days) { assert_nil Identity::Session.resume(@session.id) }
  end

  test "each use restarts the count" do
    travel(6.days) { assert Identity::Session.resume(@session.id) }
    travel(12.days) { assert Identity::Session.resume(@session.id) }
    travel(20.days) { assert_nil Identity::Session.resume(@session.id) }
  end

  test "reading without renewing does not restart the count" do
    travel(6.days) { assert_equal @session, Identity::Session.resume(@session.id, renew: false) }
    travel(7.days + 1.minute) { assert_nil Identity::Session.resume(@session.id, renew: false) }
  end
end
