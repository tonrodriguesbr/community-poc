module Community
  # Uma conversa do espaço geral.
  class Question < ApplicationRecord
    include Written

    has_many :answers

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

    # Grava a conversa ou, se a pessoa já publicou este texto neste assunto, devolve a que existe. O
    # índice único resolve dois envios ao mesmo tempo. Com erro, devolve a conversa sem gravar.
    def self.publish(user_id:, topic:, body:) = create_or_find_by(user_id:, topic:, body:)

    def topic_name = Identity.topics.find { it.key == topic }.name
  end
end
