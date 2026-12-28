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

      after_commit :signal_change, if: -> { destroyed? || saved_changes? }
    end

    # Só quem escreveu muda o próprio texto e, na conversa, a resposta aceita.
    def written_by?(user_id) = self.user_id == user_id

    # O acesso vem antes: quem saiu do curso não muda nem o que escreveu.
    def require_author(user_id)
      require_access(user_id)
      raise NotAuthor unless written_by?(user_id)
    end

    # Troca o que a pessoa escreveu e marca como editado, se algo mudou. Com erro, devolve false e não
    # grava. A trava faz quem apaga vir antes ou depois, e aí o texto não existe mais.
    def edit(user_id:, **changes)
      require_author(user_id)

      with_lock(requires_new: true) do
        assign_attributes(changes)
        self.edited_at = Time.current if changed?
        save
      end
    rescue ActiveRecord::RecordNotUnique
      errors.add(:base, "Você já publicou este texto")
      false
    end

    def edited? = edited_at.present?

    # O erro para mostrar no campo do texto.
    def body_error = errors[:base].first || errors.full_messages_for(:body).first

    # Apaga do banco, sem volta. Quem chega depois não encontra mais.
    def remove(user_id:)
      require_author(user_id)
      with_lock { destroy! }
    end

    def html = Markdown.new(body).to_html

    def excerpt = Markdown.new(body).excerpt
  end
end
