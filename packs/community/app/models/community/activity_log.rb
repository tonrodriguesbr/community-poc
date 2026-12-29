module Community
  # As conversas em que uma pessoa participou em alguns dias, no fuso do app: a que ela abriu, no dia em que
  # abriu, e a de outra pessoa em que respondeu, uma vez por dia. Só as que ela ainda pode abrir. A contagem
  # e a lista saem das mesmas entradas.
  class ActivityLog
    Entry = Data.define(:kind, :question_id, :date)

    # days é um intervalo de datas.
    def initialize(user_id:, days:)
      @user_id = user_id
      @period = days.first.in_time_zone...days.last.next_day.in_time_zone
    end

    # { Date => Integer }, só com os dias em que há algo.
    def counts = entries.map(&:date).tally

    # Na ordem em que a pessoa participou, primeiro as respondidas. Uma conversa apagada neste instante sai.
    def to_a
      questions = Question.where(id: entries.map(&:question_id)).index_by(&:id)

      entries.filter_map do |entry|
        question = questions[entry.question_id] or next
        Activity.new(kind: entry.kind, question_id: question.id, excerpt: question.excerpt)
      end
    end

    private
      def entries
        @entries ||= entries_of(:answered_question, answers.order(:created_at, :id).pluck(:question_id, :created_at)) +
          entries_of(:asked_question, asked.order(:created_at, :id).pluck(:id, :created_at))
      end

      # Várias respostas na mesma conversa, no mesmo dia, são uma entrada só.
      def entries_of(kind, rows) = rows.map { |id, at| Entry.new(kind:, question_id: id, date: at.to_date) }.uniq

      def asked = open_to_person(all_asked)

      def answers = all_answers.where(question_id: open_to_person(Question.where(id: all_answers.select(:question_id))).select(:id))

      def all_asked = Question.where(user_id: @user_id, created_at: @period)

      # Na própria conversa, responder não conta.
      def all_answers
        Answer.where(user_id: @user_id, created_at: @period).where.not(question_id: Question.where(user_id: @user_id).select(:id))
      end

      # O espaço geral é de todos. Quem saiu do curso não vê nem o que escreveu nas aulas dele.
      def open_to_person(questions)
        course_ids = questions.distinct.pluck(:course_id).compact.select { Learning.course_accessible?(user_id: @user_id, course_id: it) }
        questions.general.or(questions.where(course_id: course_ids))
      end
  end
end
