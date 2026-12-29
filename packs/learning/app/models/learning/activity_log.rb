module Learning
  # O que uma pessoa terminou em alguns dias, no fuso do app: cada aula, no dia em que a concluiu pela
  # primeira vez, e cada decisão, no dia em que respondeu. A contagem e a lista saem das mesmas consultas.
  class ActivityLog
    # days é um intervalo de datas.
    def initialize(user_id:, days:)
      @user_id = user_id
      @period = days.first.in_time_zone...days.last.next_day.in_time_zone
    end

    # { Date => Integer }, só com os dias em que há algo.
    def counts = (completions.pluck(:completed_at) + answers.pluck(:created_at)).map(&:to_date).tally

    # Na ordem em que a pessoa fez, primeiro as aulas.
    def to_a
      completions.includes(:lesson).order(:completed_at, :id).map { entry(:completed_lesson, it.lesson) } +
        answers.includes(decision_point: :lesson).order(:created_at, :id).map do |answer|
          decision = answer.decision_point
          entry(:answered_decision, decision.lesson, video_second: (decision.video_second if decision.applies?))
        end
    end

    private
      def completions = LessonProgress.where(user_id: @user_id, completed_at: @period)

      def answers = DecisionAnswer.where(user_id: @user_id, created_at: @period)

      def entry(kind, lesson, video_second: nil)
        Activity.new(kind:, lesson_id: lesson.id, title: lesson.title, video_second:, archived: lesson.archived?)
      end
  end
end
