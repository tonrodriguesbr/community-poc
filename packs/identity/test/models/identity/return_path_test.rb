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
end
