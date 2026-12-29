module Community
  # As conversas que mais interessam a uma pessoa nesta semana, cada uma com o motivo. Só do espaço geral e
  # dos cursos a que ela tem acesso.
  class WeeklyPicks
    # Depois disto, uma resposta nova já não é novidade.
    NEWS = 14.days

    # Do motivo mais forte para o mais fraco.
    REASONS = %i[ answered_you current_lesson can_help wants_to_learn unanswered recent ]

    LAST_ANSWER = <<~SQL
      JOIN LATERAL (
        SELECT user_id, created_at FROM community_answers
        WHERE question_id = community_questions.id ORDER BY created_at DESC, id DESC LIMIT 1
      ) last_answer ON TRUE
    SQL

    def initialize(user_id, limit:)
      @user_id, @limit = user_id, limit
    end

    # Uma conversa que cabe em dois motivos aparece uma vez, com o primeiro.
    def to_a
      picks = REASONS.each_with_object({}) do |reason, picked|
        missing = @limit - picked.size
        break picked unless missing.positive?

        send(reason).where.not(id: picked.keys.map(&:id)).by_activity.limit(missing).each { picked[it] = reason }
      end
      picks.map do |question, reason|
        RelevantQuestion.new(id: question.id, excerpt: question.excerpt, origin: origin_of(question, picks),
          answers_count: question.answers_count, reason:)
      end
    end

    private
      # A última resposta é de outra pessoa. Quem já aceitou uma, ou respondeu de volta, já viu.
      def answered_you
        accessible.where(user_id: @user_id, accepted_answer_id: nil).joins(LAST_ANSWER)
          .where.not(last_answer: { user_id: @user_id }).where(last_answer: { created_at: NEWS.ago.. })
      end

      def current_lesson
        lesson_id = Learning.continue_watching(@user_id)&.lesson_id
        lesson_id ? others.where(lesson_id:) : Question.none
      end

      # Só no espaço geral: uma pergunta de aula não tem assunto.
      def can_help = others.where(topic: preferences.helping_topics, accepted_answer_id: nil)

      def wants_to_learn = others.where(topic: preferences.learning_topics)

      def unanswered = others.unanswered

      def recent = others.general

      # As que ela não começou e em que ainda não respondeu.
      def others
        accessible.where.not(user_id: @user_id).where.not(id: Answer.where(user_id: @user_id).select(:question_id))
      end

      def accessible
        @course_ids ||= Learning.course_ids_of(@user_id)
        Question.general.or(Question.where(course_id: @course_ids))
      end

      def preferences = @preferences ||= Identity.preferences(@user_id)

      def origin_of(question, picks)
        return question.topic_name if question.general?

        @courses ||= Learning.courses(picks.keys.filter_map(&:course_id).uniq).index_by(&:id)
        @courses[question.course_id].title
      end
  end
end
