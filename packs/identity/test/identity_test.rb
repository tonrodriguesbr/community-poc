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

  test "tells who is an admin now, and nobody without an account is" do
    assert_equal false, Identity.admin?(@ana.id)

    @ana.update!(role: "admin")
    assert_equal true, Identity.admin?(@ana.id)
    [ @bia.id, 0, nil ].each { assert_equal false, Identity.admin?(it), it.inspect }

    @ana.update!(role: "member")
    assert_equal false, Identity.admin?(@ana.id)
  end

  # Busca de pessoas

  test "finds people by part of the name, whatever the case and the accents" do
    joao = create_user("João Ávila", "outro@x.com")
    decomposed = create_user("Joa\u0303o Prado", "mais-um@x.com")

    [ "joao", "JOÃO", "oão", " joao " ].each { assert_equal [ joao.profile, decomposed.profile ], Identity.search_profiles(it), it }
    assert_equal [ joao.profile ], Identity.search_profiles("avila")
    assert_equal [ joao.profile ], Identity.search_profiles("joao  avila")
    assert_empty Identity.search_profiles("maria")
  end

  test "finds a person by the whole email, and nobody by part of it" do
    assert_equal [ @ana.profile ], Identity.search_profiles(" ANA@x.com ")
    [ "ana@", "@x.com", "ana@x.co", "x.com" ].each { assert_empty Identity.search_profiles(it), it }
  end

  test "the signs of LIKE only find who has them in the name" do
    percent = create_user("Ana 100% Rails", "p@x.com")
    underscore = create_user("bia_dev", "u@x.com")

    assert_equal [ percent.profile ], Identity.search_profiles("0%")
    assert_equal [ underscore.profile ], Identity.search_profiles("a_d")
    assert_empty Identity.search_profiles("%%")
    assert_empty Identity.search_profiles("__")
  end

  test "searches only from 2 letters on" do
    [ nil, "", " ", "a", " a ", "%", "\0a" ].each { assert_empty Identity.search_profiles(it), it.inspect }
    assert_equal [ @ana.profile ], Identity.search_profiles("an")
  end

  test "brings at most 10 people, in alphabetical order" do
    11.downto(1) { create_user("Érico #{format("%02d", it)}", "e#{it}@x.com") }
    create_user("eric", "eric@x.com")

    assert_equal [ "eric", *(1..9).map { "Érico 0#{it}" } ], Identity.search_profiles("eric").map(&:name)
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
