module Community
  # Uma lista de conversas, com os filtros escolhidos e uma página: a do espaço geral, a de uma aula ou a
  # de um curso. Recebe o que veio no endereço, e o que não vale é ignorado. Só consulta o banco quando
  # alguém lê as conversas.
  class QuestionList
    PER_PAGE = 20

    # Quantas a página do curso mostra.
    HIGHLIGHTS = 2

    attr_reader :topic, :requested_page, :lesson_id, :course_id

    # As perguntas de uma aula, com o Learning::LessonSummary dela, só para quem tem acesso ao curso.
    def self.of_lesson(lesson, user_id:, **filters)
      NoAccess.check(user_id:, course_id: lesson.course_id)
      new(lesson_id: lesson.id, course_id: lesson.course_id, **filters.except(:topic))
    end

    # As perguntas de todas as aulas de um curso, só para quem tem acesso a ele.
    def self.of_course(course_id, user_id:, **filters)
      NoAccess.check(user_id:, course_id:)
      new(course_id:, **filters.except(:topic))
    end

    # Direto, só a do espaço geral: as outras passam pela conferência de acesso acima.
    def initialize(topic: nil, unanswered: nil, page: nil, lesson_id: nil, course_id: nil)
      @lesson_id, @course_id = lesson_id, course_id
      @topic = topic if Identity.topics.any? { it.key == topic }
      @unanswered = unanswered == "1"
      @requested_page = page.to_s.match?(/\A\d+\z/) ? [ page.to_i, 1 ].max : 1
    end

    def unanswered? = @unanswered

    def filtered? = topic.present? || unanswered?

    def questions = @questions ||= matching.by_activity.limit(PER_PAGE).offset((page - 1) * PER_PAGE).to_a

    # As que convidam a entrar no fórum: primeiro as que ninguém respondeu, depois as outras.
    def highlights
      place.by_activity.reorder(Arel.sql("activity.answers_count = 0 DESC, last_activity_at DESC"), id: :desc).limit(HIGHLIGHTS).to_a
    end

    # Quantas conversas o lugar tem ao todo, em qualquer página e com qualquer filtro.
    def total = place.count

    # Quantas pessoas têm pergunta sem nenhuma resposta, sem contar quem está olhando.
    def people_waiting(except:) = place.unanswered.where.not(user_id: except).distinct.count(:user_id)

    # Quantas perguntas não têm nenhuma resposta, também as da própria pessoa: é o que a lista filtrada mostra.
    def unanswered_count = place.unanswered.count

    # Depois da última página, vale a última: ela muda quando uma conversa sai do filtro.
    def page = [ requested_page, last_page ].min

    def previous_page = (page - 1 if page > 1)

    def next_page = (page + 1 if page < last_page)

    private
      def last_page = @last_page ||= [ matching.count.fdiv(PER_PAGE).ceil, 1 ].max

      def matching
        questions = topic ? place.where(topic:) : place
        unanswered? ? questions.unanswered : questions
      end

      def place
        if lesson_id then Question.where(lesson_id:)
        elsif course_id then Question.where(course_id:)
        else Question.general
        end
      end
  end
end
