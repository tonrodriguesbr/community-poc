require "test_helper"

class MarkdownTest < ActiveSupport::TestCase
  test "shows blocks of code, with their indentation" do
    assert_html "<pre tabindex=\"0\"><code>def a\n  &lt;b&gt;\nend\n</code></pre>", "```ruby\ndef a\n  <b>\nend\n```"
  end

  test "shows code in a sentence, bold and italic" do
    assert_html "<p>use <code>a &lt; b</code>, <strong>já</strong> e <em>bem</em></p>", "use `a < b`, **já** e *bem*"
  end

  test "shows lists, one inside the other, and keeps the first number" do
    assert_html "<ul><li><p>a</p><ul><li><p>b</p></li></ul></li></ul>", "- a\n  - b"
    assert_html '<ol start="3"><li><p>a</p></li><li><p>b</p></li></ol>', "3. a\n4. b"
  end

  test "shows quotes" do
    assert_html "<blockquote><p>a</p></blockquote><p>b</p>", "> a\n\nb"
  end

  test "one line break is one line break on the screen" do
    assert_html "<p>a<br>b</p><p>c</p>", "a\nb\n\nc"
  end

  test "a title becomes bold text" do
    assert_html "<p><strong>Título</strong></p><p>a</p>", "# Título\na"
  end

  test "HTML written by a person is text" do
    assert_html "<p>&lt;b&gt;oi&lt;/b&gt;</p>", "<b>oi</b>"
    assert_html "<p>&lt;script&gt;<br>alert(1)<br>&lt;/script&gt;</p>", "<script>\nalert(1)\n</script>"
    assert_html "<p>&lt;img src=x onerror=alert(1)&gt;</p>", "&lt;img src=x onerror=alert(1)&gt;"
  end

  test "of an image, only the alternative text is left" do
    assert_html "<p>antes o gráfico depois</p>", "antes ![o *gráfico*](https://x.com/a.png \"t\") depois".delete("*")
    assert_no_match(/<img|x\.com/, html("![a](https://x.com/a.png)"))
  end

  test "an http or https link opens in another tab, with or without markup" do
    link = ->(href, text) { "<p><a href=\"#{href}\" target=\"_blank\" rel=\"noopener noreferrer nofollow\">#{text}</a></p>" }

    assert_html link["https://x.com/?a=1&amp;b=2", "aqui"], "[aqui](https://x.com/?a=1&b=2)"
    assert_html link["HTTP://x.com", "aqui"], "[aqui](HTTP://x.com 'título')"
    assert_html link["https://x.com/a_b_c", "https://x.com/a_b_c"], "https://x.com/a_b_c"
    # Sem texto, mostra o endereço: um link vazio não daria para ver nem alcançar.
    assert_html link["https://x.com/a", "https://x.com/a"].sub("<p>", "<p>ver "), "ver [](https://x.com/a)"
    assert_html link["https://x.com/&quot;onclick=&quot;a", "a"], "[a](<https://x.com/\"onclick=\"a>)"
  end

  test "a link to any other address is only its text" do
    [ "javascript:alert(1)", "JaVaScRiPt:alert(1)", "java&#x0A;script:alert(1)", "data:text/html,a", "vbscript:a", "//x.com",
      "/sair", "ftp://x.com", "mailto:a@x.com", "https:x.com" ].each do |address|
      assert_html "<p>aqui</p>", "[aqui](#{address})"
    end
    assert_html "<p>a@x.com</p>", "a@x.com"
  end

  test "formats up to 20 levels of quotes and lists, and shows deeper ones as they were written" do
    assert_equal 20, html("#{">" * 20} a").scan("<blockquote>").size
    assert_equal 20, html("#{"- " * 20}a").scan("<ul>").size

    [ 21, 500, 4_999 ].each { assert_raw "#{">" * it} a" }
    assert_raw "#{"- " * 21}a"
    assert_raw "#{"> - " * 10}> a"
    assert_equal 20, html("#{"> - " * 10}a").scan(/<blockquote>|<ul>/).size
  end

  test "counts the levels, not how many quotes and lists there are" do
    assert_equal 30, html(([ "> a" ] * 30).join("\n\n")).scan("<blockquote>").size
  end

  test "shows as written a text that would be invisible, or that nests anything else too deep" do
    [ "---", "![](https://x.com/a.png)", "[a]: https://x.com", "#{"![" * 1_500}a#{"](b)" * 500}" ].each { assert_raw it }
  end

  test "no text of 20,000 characters raises, in a thread as small as the one of the server" do
    [ ">", "- ", "*a ", "*a **b ", "[", "![", "`", "<", "_a", "1. ", "&", "\\", "~~~\n", "[a](", "> - " ].each do |piece|
      text = (piece * 20_000).first(20_000)
      Thread.new { Markdown.new(text).then { [ it.to_html, it.excerpt ] } }.value.each { assert_kind_of String, it }
    end
  end

  test "cleans what came from a field, and keeps the indentation of the first line" do
    assert_equal "    código\nfim", Markdown.clean("\r\n  \r\n    código\r\nfim \r\n\0")
    assert_equal "", Markdown.clean(" \n ")
  end

  # Começo do texto, na lista

  test "the excerpt has no symbols and fits in one line" do
    assert_equal "Título um dois código fim https://x.com", excerpt("# Título\n\n- **um**\n- *dois*\n\n```\ncódigo\n```\n[fim](https://x.com) https://x.com")
    assert_equal "a <b>c</b> d", excerpt("a <b>c</b>\nd")
  end

  test "the excerpt ends in a whole word, or in the middle of one that does not fit" do
    assert_equal "#{([ "palavra" ] * 20).join(" ")}…", excerpt("palavra " * 30)
    assert_equal "#{"a" * 159}…", excerpt("a" * 5_000)
    assert_equal "a" * 160, excerpt("a" * 160)
  end

  test "the excerpt of a text shown as written is how it was written" do
    assert_equal "---", excerpt("---")
    assert_equal "#{">" * 159}…", excerpt(">" * 500)
  end

  private
    def html(text) = Markdown.new(text).to_html

    def excerpt(text) = Markdown.new(text).excerpt

    def assert_html(expected, text)
      assert_equal expected, html(text)
      assert_predicate html(text), :html_safe?
    end

    def assert_raw(text) = assert_html("<p class=\"markdown__raw\">#{ERB::Util.html_escape(text)}</p>", text)
end
