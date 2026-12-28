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

  test "tells whose session it is, without renewing it, and nothing after it ended" do
    session = @ana.sessions.create!

    travel(6.days) { assert_equal @ana.id, Identity.user_id_for_session(session.id) }
    travel(8.days) { assert_nil Identity.user_id_for_session(session.id) }
    [ nil, 0 ].each { assert_nil Identity.user_id_for_session(it) }

    session.destroy
    assert_nil Identity.user_id_for_session(session.id)
  end

  test "the topics are a fixed list, in this order" do
    assert_equal({ "postgresql" => "PostgreSQL", "jobs" => "Filas e jobs", "architecture" => "Arquitetura",
      "observability" => "Observabilidade", "testing" => "Testes", "rails" => "Rails" },
      Identity.topics.to_h { [ it.key, it.name ] })
    assert_equal "postgresql", Identity.topics.first.key
  end

  test "the preferences bring only what the person wants to learn, and are empty without an account" do
    @ana.choose_topics(learn: %w[ rails ], help: %w[ jobs ])

    assert_equal %w[ rails ], Identity.preferences(@ana.id).learning_topics
    assert_empty Identity.preferences(@bia.id).learning_topics
    [ 0, nil ].each { assert_empty Identity.preferences(it).learning_topics }
  end

  test "tells the step to remind of, and none without an account" do
    assert_equal "apresentacao", Identity.preferences(@ana.id).pending_step
    assert_nil Identity.preferences(0).pending_step

    @ana.close_onboarding
    assert_nil Identity.preferences(@ana.id).pending_step
  end

  test "is short on time only with less than 1 hour" do
    { "under_1h" => true, "from_1h_to_3h" => false, "over_3h" => false, nil => false }.each do |weekly_time, short|
      @ana.update!(weekly_time:)
      assert_equal short, Identity.preferences(@ana.id).short_on_time?, weekly_time.inspect
    end
    assert_equal false, Identity.preferences(0).short_on_time?
  end

  private
    def create_user(name, email) = Identity::User.create!(name:, email:, password: "segredo-da-ana")
end
