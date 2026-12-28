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

  test "keeps only what the person opened, and not what Turbo asks for on its own" do
    assert navigation?
    assert_not navigation?("REQUEST_METHOD" => "POST")
    assert_not navigation?("HTTP_X_SEC_PURPOSE" => "prefetch")
    assert_not navigation?("HTTP_TURBO_FRAME" => "conversation_12")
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

  test "one path waiting for the login and another for the end of the first access fit in the cookie" do
    longest = "/?q=#{"a" * (Identity::ReturnPath::MAX_BYTES - 6)}"
    assert_equal longest, Identity::ReturnPath.for(longest)
    assert_equal "/", Identity::ReturnPath.for("#{longest}a")

    cookies = ActionDispatch::Request.new(Rails.application.env_config.merge("HTTP_HOST" => "localhost")).cookie_jar
    session = { session_id: SecureRandom.hex(16), _csrf_token: SecureRandom.urlsafe_base64(32), return_to: longest,
      after_onboarding: Identity::ReturnPath.keep(longest, user_id: 2**62) }

    # Acima de 4 KB, o Rails levanta CookieOverflow.
    assert_nothing_raised { cookies.encrypted[:_community_poc_session] = { value: session } }
    assert_raises(ActionDispatch::Cookies::CookieOverflow) do
      cookies.encrypted[:_community_poc_session] = { value: session.merge(return_to: longest * 3) }
    end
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
    def navigation?(env = {}) = Identity::ReturnPath.navigation?(ActionDispatch::TestRequest.create(env))

    # Vai e volta do cookie da sessão, que guarda JSON.
    def after_onboarding(path)
      kept = JSON.parse(Identity::ReturnPath.keep(path, user_id: 1).to_json)
      Identity::ReturnPath.after_onboarding(kept, user_id: 1)
    end
end
