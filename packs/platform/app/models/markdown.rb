# O único lugar que transforma em HTML o que uma pessoa escreveu. Só saem daqui as marcações do case
# de render: o resto vira texto, e o tag e o safe_join escapam todo texto.
class Markdown
  include ActionView::Helpers::TagHelper
  include ActionView::Helpers::OutputSafetyHelper

  # De citação e de lista, uma dentro da outra.
  MAX_LEVELS = 20

  # Bem acima dos 20 níveis, porque cada lista conta duas vezes e o negrito também é um nó. Um texto
  # mais fundo que isso dá erro na gem, antes de esgotar a pilha do Ruby aqui.
  PARSER = Commonmarker.new(options: { parse: { max_nesting_depth: 100 }, extension: { autolink: true } })

  EXCERPT_LENGTH = 160

  # As linhas em branco do começo saem, mas o recuo da primeira linha fica: pode ser código.
  BLANK_START = /\A(?:[[:blank:]]*\n)+/
  BLANK_END = /[[:space:]]+\z/

  # O texto de um campo, para gravar. O navegador envia cada quebra de linha como dois caracteres, e a
  # pessoa conta um. O PostgreSQL não aceita o caractere nulo.
  def self.clean(text) = text.delete("\0").gsub(/\r\n?/, "\n").sub(BLANK_END, "").sub(BLANK_START, "")

  def initialize(text)
    @text = text
  end

  # Um texto fundo demais, com erro ou que ficaria invisível aparece como foi escrito.
  def to_html
    document ? render(document) : tag.p(@text, class: "markdown__raw")
  end

  # O começo do texto em uma linha, sem os símbolos do Markdown.
  def excerpt
    (document ? plain_text(document) : @text).squish.truncate(EXCERPT_LENGTH, separator: " ", omission: "…")
  end

  private
    # nil se o texto não deve ser transformado.
    def document
      return @document if defined?(@document)

      @document = PARSER.parse(@text).then { it unless levels(it) > MAX_LEVELS || plain_text(it).blank? }
    rescue => error
      Rails.logger.warn "Markdown could not parse a text: #{error.class}: #{error.message}"
      @document = nil
    end

    def levels(node)
      own = node.type.in?(%i[ block_quote list ]) ? 1 : 0
      own + (node.map { levels(it) }.max || 0)
    end

    def render(node)
      case node.type
      when :paragraph then tag.p(children(node))
      when :heading then tag.p(tag.strong(children(node)))
      when :strong then tag.strong(children(node))
      when :emph then tag.em(children(node))
      when :block_quote then tag.blockquote(children(node))
      when :list then node.list_type == :ordered ? tag.ol(children(node), start: node.list_start) : tag.ul(children(node))
      when :item then tag.li(children(node))
      # Com tabindex, dá para rolar uma linha longa pelo teclado.
      when :code_block then tag.pre(tag.code(node.literal), tabindex: 0)
      when :code then tag.code(node.literal)
      when :link then link(node)
      when :softbreak, :linebreak then tag.br
      when :text, :html_inline then node.literal
      when :html_block then tag.p(safe_join(node.literal.chomp.split("\n", -1), tag.br))
      # Da imagem sobra o texto alternativo, que são os filhos dela.
      else children(node)
      end
    end

    def children(node) = safe_join(node.map { render(it) })

    def link(node)
      text = children(node)
      return text unless node.url.match?(%r{\Ahttps?://}i)

      # Em outra aba, para não perder uma resposta que a pessoa esteja escrevendo.
      tag.a(text.presence || node.url, href: node.url, target: "_blank", rel: "noopener noreferrer nofollow")
    end

    def plain_text(node)
      case node.type
      when :text, :code, :code_block, :html_inline, :html_block then node.literal
      when :softbreak, :linebreak then " "
      when :paragraph, :heading, :item then "#{node.map { plain_text(it) }.join} "
      else node.map { plain_text(it) }.join
      end
    end
end
