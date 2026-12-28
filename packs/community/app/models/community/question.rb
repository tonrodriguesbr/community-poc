module Community
  # Uma conversa do espaço geral.
  class Question < ApplicationRecord
    include Written

    # Da mais antiga para a mais nova.
    has_many :answers, -> { order(:created_at, :id) }
    belongs_to :accepted_answer, class_name: "Community::Answer", optional: true

    after_commit :signal_change, on: %i[ update destroy ], if: -> { destroyed? || saved_changes? }

    # Só vêm preenchidos na lista.
    attribute :answers_count, :integer
    attribute :last_activity_at, :datetime

    validates :topic, inclusion: { in: Identity.topics.map(&:key), message: "Escolha um assunto" }

    ACTIVITY = <<~SQL
      LEFT JOIN LATERAL (
        SELECT COUNT(*) AS answers_count, MAX(created_at) AS last_answer_at
        FROM community_answers WHERE question_id = community_questions.id
      ) activity ON TRUE
    SQL

    # Da atividade mais recente para a mais antiga: a última resposta ou, sem nenhuma, o começo da conversa.
    scope :by_activity, -> {
      joins(ACTIVITY)
        .select("community_questions.*", "activity.answers_count",
          "COALESCE(activity.last_answer_at, community_questions.created_at) AS last_activity_at")
        .order("last_activity_at DESC", id: :desc)
    }

    # Sem nenhuma resposta, nem de quem começou a conversa.
    scope :unanswered, -> { where.missing(:answers) }

    # Grava a conversa ou, se a pessoa já publicou este texto neste assunto, devolve a que existe. O
    # índice único resolve dois envios ao mesmo tempo. Com erro, devolve a conversa sem gravar.
    def self.publish(user_id:, topic:, body:) = create_or_find_by(user_id:, topic:, body:)

    # Marca a resposta que resolveu, no lugar da que estava marcada. Pode ser da própria pessoa. A trava
    # faz quem apaga a conversa ou a resposta vir antes ou depois, e aí ela não existe mais.
    def accept(answer_id, user_id:)
      require_author(user_id)
      with_lock { update!(accepted_answer: answers.find(answer_id)) }
    rescue ActiveRecord::InvalidForeignKey
      raise ActiveRecord::RecordNotFound
    end

    def undo_acceptance(user_id:)
      require_author(user_id)
      with_lock { update!(accepted_answer: nil) }
    end

    def solved? = accepted_answer_id.present?

    def topic_name = Identity.topics.find { it.key == topic }.name

    # A parte da página com a conversa e as respostas.
    def block_id = "conversation_#{id}"

    # Avisa as páginas com a conversa aberta de que esse bloco mudou. Só o ID dele passa pelo canal: cada
    # navegador busca as respostas com a própria sessão. O que foi gravado vale mesmo que o aviso falhe.
    def signal_change
      Turbo::StreamsChannel.broadcast_stream_to(self, content: block_id)
    rescue => error
      Rails.logger.error "Community could not signal #{block_id}: #{error.class}: #{error.message}"
    end
  end
end
