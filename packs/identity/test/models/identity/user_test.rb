require "test_helper"

class Identity::UserTest < ActiveSupport::TestCase
  test "stores the email trimmed and in lowercase" do
    assert_equal "ana@x.com", create_user(email: " Ana@X.com ").email
  end

  test "stores the name without surrounding spaces" do
    assert_equal "Ana", create_user(name: "  Ana ").name
  end

  test "refuses an email that already has an account, whatever the case" do
    create_user(email: "ana@x.com")
    other = build_user(email: "ANA@x.com")

    assert_no_difference(-> { Identity::User.count }) { assert_not other.register }
    assert_equal [ "E-mail já está em uso" ], other.errors.full_messages
  end

  test "the database refuses a duplicate email that skips validation" do
    create_user(email: "ana@x.com")

    assert_raises(ActiveRecord::RecordNotUnique) do
      build_user(email: "ana@x.com").save(validate: false)
    end
  end

  test "losing the race for an email becomes an error on the field" do
    late = build_user(email: "ana@x.com")
    # A outra conta nasce depois da validação e antes do INSERT.
    late.define_singleton_method(:create_or_update) do |**options, &block|
      Identity::User.insert({ name: "Ana", email: "ana@x.com", password_digest: "x" })
      super(**options, &block)
    end

    assert_not late.register
    assert_equal [ "E-mail já está em uso" ], late.errors.full_messages
  end

  test "requires a name that is not only spaces" do
    [ nil, "", "   " ].each do |name|
      user = build_user(name:)
      assert_not user.register
      assert_equal [ "Nome não pode ficar em branco" ], user.errors.full_messages
    end
  end

  test "refuses an invalid email" do
    { "" => "E-mail não pode ficar em branco", "ana" => "E-mail não é válido" }.each do |email, message|
      user = build_user(email:)
      assert_not user.register
      assert_equal [ message ], user.errors.full_messages
    end
  end

  test "requires a password of at least 8 characters" do
    assert build_user(password: "a" * 8).valid?

    { "" => "Senha não pode ficar em branco",
      "a" * 7 => "Senha precisa ter no mínimo 8 caracteres",
      " " * 7 => "Senha precisa ter no mínimo 8 caracteres" }.each do |password, message|
      user = build_user(password:)
      assert_not user.register
      assert_equal [ message ], user.errors.full_messages
    end
  end

  test "accepts a password up to 72 bytes" do
    assert build_user(password: "a" * 72).valid?
    assert build_user(password: "é" * 36).valid?

    [ "a" * 73, "é" * 37 ].each do |password|
      user = build_user(password:)
      assert_not user.register
      assert_match(/72 bytes/, user.errors.full_messages.sole)
    end
  end

  test "stores only a bcrypt hash of the password" do
    user = create_user(password: "segredo-da-ana")
    row = Identity::User.connection.select_one("SELECT * FROM identity_users WHERE id = #{user.id}")

    assert BCrypt::Password.new(row["password_digest"]).is_password?("segredo-da-ana")
    assert_not_includes row.values.join(" "), "segredo-da-ana"
  end

  test "keeps the password out of the log" do
    filter = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)

    assert_equal "[FILTERED]", filter.filter("password" => "segredo-da-ana")["password"]
  end

  test "exposes the introduction to other modules, and never the email" do
    user = create_user(name: "Ana", headline: "Backend em uma fintech", current_work: "Relatórios")

    assert_equal({ id: user.id, name: "Ana", headline: "Backend em uma fintech", current_work: "Relatórios" },
      user.profile.to_h)
  end

  # Papel

  test "every account starts as a member, and what the forms send does not change that" do
    user = create_user
    assert_predicate user, :member?

    user.finish_onboarding(weekly_time: "")
    assert_predicate user.reload, :member?
  end

  test "the role is member or admin, for the model and for the database" do
    user = create_user
    [ "root", "", nil ].each { assert_not user.update(role: it), it.inspect }
    assert_predicate user.reload, :member?

    [ "'root'", "NULL" ].each do |role|
      assert_raises(ActiveRecord::StatementInvalid) do
        Identity::User.transaction(requires_new: true) { Identity::User.connection.execute("UPDATE identity_users SET role = #{role}") }
      end
    end
  end

  test "the role never leaves in what describes the person to others" do
    assert_not_includes Identity::Profile.members, :role
  end

  # Primeiro acesso

  test "stores the introduction without surrounding spaces, and a blank one as empty" do
    user = create_user(headline: "  Backend ", current_work: "   ")
    assert_equal [ "Backend", nil ], [ user.headline, user.current_work ]

    user.update!(headline: "")
    assert_nil user.reload.headline
  end

  test "accepts an introduction up to the limit, counted without the surrounding spaces" do
    user = create_user(headline: " #{"é" * 60} ", current_work: "a" * 140)

    assert_equal [ 60, 140 ], [ user.reload.headline.size, user.current_work.size ]
  end

  test "refuses an introduction over the limit and stores nothing of it" do
    user = create_user(headline: "Backend", current_work: "Relatórios")

    assert_not user.update(headline: "a" * 61, current_work: "Filas")
    assert_equal [ "O que você faz precisa ter no máximo 60 caracteres" ], user.errors.full_messages
    assert_not user.update(headline: "Frontend", current_work: "a" * 141)
    assert_equal [ "Em que trabalha agora precisa ter no máximo 140 caracteres" ], user.errors.full_messages

    assert_equal [ "Backend", "Relatórios" ], user.reload.then { [ it.headline, it.current_work ] }
  end

  test "stores the topics of each question, in the order of the list" do
    user = create_user
    assert user.choose_topics(learn: %w[ rails postgresql ], help: %w[ rails ])

    assert_equal [ [ "PostgreSQL", "Rails" ], [ "Rails" ] ], topics_of(user)
    assert_equal [ %w[ postgresql rails ], %w[ rails ] ], user.preferences.then { [ it.learning_topics, it.helping_topics ] }
  end

  test "a new choice replaces the one before, and an empty one clears it" do
    user = create_user
    user.choose_topics(learn: %w[ rails jobs ], help: %w[ testing ])
    kept = user.interests.find_by!(kind: "learn", topic: "jobs")

    user.choose_topics(learn: %w[ jobs architecture ])
    assert_equal [ [ "Filas e jobs", "Arquitetura" ], [] ], topics_of(user)
    assert_includes user.interests.reload, kept

    assert user.choose_topics
    assert_equal [ [], [] ], topics_of(user)
  end

  test "refuses a topic outside the list and keeps the ones before" do
    user = create_user
    user.choose_topics(learn: %w[ rails ], help: %w[ jobs ])

    [ { learn: %w[ testing cobol ] }, { learn: %w[ testing ], help: %w[ Rails ] }, { help: [ "" ] },
      { learn: "cobol" }, { learn: "rails" }, { help: { "a" => "rails" } }, { learn: nil } ].each do |answers|
      user.errors.clear
      assert_not user.choose_topics(**answers), answers.inspect
      assert_equal [ "Um dos assuntos não está na lista" ], user.errors.full_messages
      assert_equal [ [ "Rails" ], [ "Filas e jobs" ] ], topics_of(user)
    end
  end

  test "a topic sent twice is stored once, and the database refuses a repeated one" do
    user = create_user
    user.choose_topics(learn: %w[ rails rails ])

    assert_equal 1, user.interests.count
    assert_raises(ActiveRecord::RecordNotUnique) { user.interests.create!(kind: "learn", topic: "rails") }
  end

  test "stores the time per week, and nothing for who prefers not to say" do
    user = create_user
    %w[ under_1h from_1h_to_3h over_3h ].each do |weekly_time|
      assert user.update(weekly_time:)
      assert_equal weekly_time, user.reload.preferences.weekly_time
    end

    assert user.update(weekly_time: "")
    assert_nil user.reload.weekly_time
  end

  test "refuses a time outside the list, and so does the database" do
    user = create_user(weekly_time: "over_3h")

    assert_not user.update(weekly_time: "10h")
    assert_equal [ "O tempo por semana não está na lista" ], user.errors.full_messages
    assert_equal "over_3h", user.reload.weekly_time
    assert_raises(ActiveRecord::StatementInvalid) do
      Identity::User.transaction(requires_new: true) { Identity::User.connection.execute("UPDATE identity_users SET weekly_time = '10h'") }
    end
  end

  test "the time per week never leaves in what describes the person to others" do
    user = create_user(weekly_time: "under_1h")

    assert_not_includes Identity::Profile.members, :weekly_time
    assert_not_includes Identity.profiles([ user.id ]).sole.to_h.values, "under_1h"
  end

  test "reminds of the first step without an answer, and one field is enough to answer it" do
    user = create_user
    assert_equal "apresentacao", user.pending_step

    user.update!(current_work: "Relatórios")
    assert_equal "assuntos", user.pending_step
    user.choose_topics(help: %w[ rails ])
    assert_equal "tempo", user.pending_step
    user.update!(weekly_time: "over_3h")
    assert_nil user.pending_step

    user.update!(current_work: nil)
    assert_equal "apresentacao", user.pending_step
    user.update!(headline: "Backend")
    assert_nil user.pending_step
  end

  test "finishing the last step ends the reminder for good, even with everything blank" do
    user = create_user
    assert user.finish_onboarding(weekly_time: "")
    assert_nil user.reload.pending_step

    closed_at = user.onboarding_closed_at
    travel(1.day) { user.finish_onboarding(weekly_time: "under_1h") }
    user.update!(weekly_time: nil, headline: "")
    assert_nil user.reload.pending_step
    assert_equal closed_at, user.onboarding_closed_at
  end

  test "an error on the last step does not end the reminder" do
    user = create_user(weekly_time: "over_3h")

    assert_not user.finish_onboarding(weekly_time: "10h")
    assert_equal [ "apresentacao", "over_3h" ], user.reload.then { [ it.pending_step, it.weekly_time ] }
  end

  test "dismissing ends the reminder of that person only, and twice is the same as once" do
    ana, beto = create_user, create_user(email: "beto@x.com")
    2.times { Identity::User.find(ana.id).close_onboarding }

    assert_nil ana.reload.pending_step
    assert_equal "apresentacao", beto.reload.pending_step
  end

  test "the topics of one person do not change the ones of another" do
    ana, beto = create_user, create_user(email: "beto@x.com")
    beto.choose_topics(learn: %w[ jobs ])
    ana.choose_topics(learn: %w[ rails ])
    ana.update!(headline: "Backend")

    assert_equal [ [ "Filas e jobs" ], [] ], topics_of(beto)
    assert_nil beto.reload.headline
  end

  test "authenticates with the right password, whatever the case of the email" do
    user = create_user(email: "ana@x.com")

    assert_equal user, Identity::User.authenticate_by(email: " ANA@x.com ", password: "segredo-da-ana")
  end

  test "does not authenticate a wrong password or an unknown email" do
    create_user(email: "ana@x.com")

    assert_nil Identity::User.authenticate_by(email: "ana@x.com", password: "errada-errada")
    assert_nil Identity::User.authenticate_by(email: "bia@x.com", password: "segredo-da-ana")
    assert_nil Identity::User.authenticate_by(email: "", password: "")
  end

  test "resetting the password replaces it and ends every session of that account" do
    user = create_user(email: "ana@x.com")
    2.times { user.sessions.create! }
    other = create_user(email: "bia@x.com").sessions.create!

    temporary = Identity::User.reset_password(" ANA@x.com ")

    assert_equal user, Identity::User.authenticate_by(email: "ana@x.com", password: temporary)
    assert_nil Identity::User.authenticate_by(email: "ana@x.com", password: "segredo-da-ana")
    assert_equal [ other ], Identity::Session.all.to_a
  end

  test "resetting the password of an unknown email changes nothing" do
    create_user(email: "ana@x.com").sessions.create!

    assert_no_changes -> { [ Identity::User.pluck(:password_digest), Identity::Session.count ] } do
      assert_nil Identity::User.reset_password("bia@x.com")
      assert_nil Identity::User.reset_password(nil)
    end
  end

  private
    def topics_of(user) = Identity::User.find(user.id).then { |stored| %w[ learn help ].map { stored.topics(it).map(&:name) } }

    def build_user(**attributes)
      Identity::User.new(name: "Ana", email: "ana@x.com", password: "segredo-da-ana", **attributes)
    end

    def create_user(**attributes) = build_user(**attributes).tap(&:save!)
end
