module Community
  # O que a conversa e a resposta têm em comum: um texto em Markdown, escrito por uma pessoa.
  module Written
    extend ActiveSupport::Concern

    MAX_LENGTH = 5_000

    # As linhas em branco do começo saem, mas o recuo da primeira linha fica: pode ser código.
    BLANK_START = /\A(?:[[:blank:]]*\n)+/
    BLANK_END = /[[:space:]]+\z/

    included do
      # O navegador envia cada quebra de linha como dois caracteres, e a pessoa conta um. O
      # PostgreSQL não aceita o caractere nulo.
      normalizes :body, with: ->(body) {
        body.delete("\0").gsub(/\r\n?/, "\n").sub(BLANK_END, "").sub(BLANK_START, "")
      }

      validates :user_id, presence: true
      validates :body, presence: true, length: { maximum: MAX_LENGTH }
    end

    # Só quem escreveu muda o próprio texto e, na conversa, a resposta aceita.
    def written_by?(user_id) = self.user_id == user_id

    def html = Markdown.new(body).to_html

    def excerpt = Markdown.new(body).excerpt

    private
      def require_author(user_id)
        raise NotAuthor unless written_by?(user_id)
      end
  end
end
