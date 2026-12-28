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
    def build_user(**attributes)
      Identity::User.new(name: "Ana", email: "ana@x.com", password: "segredo-da-ana", **attributes)
    end

    def create_user(**attributes) = build_user(**attributes).tap(&:save!)
end
