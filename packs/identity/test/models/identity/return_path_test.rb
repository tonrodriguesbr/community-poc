require "test_helper"

class Identity::ReturnPathTest < ActiveSupport::TestCase
  test "goes back to an internal path, with its query" do
    [ "/", "/?de=teste", "/cursos/1/aulas/2?t=754" ].each do |path|
      assert_equal path, Identity::ReturnPath.for(path)
    end
  end

  test "goes home instead of to another site" do
    [ "https://fora.com", "//fora.com", "/\\fora.com", "/\t/fora.com", "/\n/fora.com", "\n//fora.com",
      "javascript:alert(1)", "fora.com", "/ok\nhttps://fora.com" ].each do |path|
      assert_equal "/", Identity::ReturnPath.for(path), path.inspect
    end
  end

  test "goes home when nothing was asked for" do
    assert_equal "/", Identity::ReturnPath.for(nil)
    assert_equal "/", Identity::ReturnPath.for("")
  end

  test "goes home when the path would not fit in the cookie" do
    assert_equal "/", Identity::ReturnPath.for("/?q=#{"a" * 4_000}")
    # Curto em caracteres, mas cada & vira \u0026 no JSON do cookie.
    assert_equal "/", Identity::ReturnPath.for("/?#{"a=1&" * 300}")
  end

  test "after the first access, goes to the page asked for before the account" do
    assert_equal "/incidentes/1", after_onboarding("/incidentes/1")
    assert_equal "/", after_onboarding("/")
    assert_equal "/", after_onboarding(nil)
    assert_equal "/", after_onboarding("//fora.com")
  end

  test "after the first access, never repeats its steps" do
    assert_equal "/", after_onboarding("/primeiro-acesso/apresentacao")
    assert_equal "/", after_onboarding("/primeiro-acesso/apresentacao?de=menu")
  end

  test "the page one person asked for does not take another one there" do
    kept = Identity::ReturnPath.keep("/incidentes/1", user_id: 1)

    assert_equal "/", Identity::ReturnPath.after_onboarding(kept, user_id: 2)
    assert_equal "/", Identity::ReturnPath.after_onboarding(nil, user_id: 1)
  end

  private
    # Vai e volta do cookie da sessão, que guarda JSON.
    def after_onboarding(path)
      kept = JSON.parse(Identity::ReturnPath.keep(path, user_id: 1).to_json)
      Identity::ReturnPath.after_onboarding(kept, user_id: 1)
    end
end
