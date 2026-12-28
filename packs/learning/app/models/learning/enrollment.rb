module Learning
  class Enrollment < ApplicationRecord
    # Aulas concluídas sobre o total. Arredonda para baixo: 100% é só com todas.
    Progress = Data.define(:completed, :total) do
      def percent = total.zero? ? 0 : completed * 100 / total
    end

    belongs_to :course

    validates :user_id, presence: true

    # Os cursos em andamento da pessoa, do mais recente para o mais antigo em atividade.
    def self.in_progress_of(user_id) = where(user_id:, completed_at: nil).sort_by(&:last_activity_at).reverse

    def completed? = completed_at.present?

    # O último sinal da pessoa no curso: a matrícula, uma posição salva ou uma aula concluída.
    def last_activity_at = [ created_at, progresses.maximum(:updated_at) ].compact.max

    # Onde a pessoa parou: a aula pendente com a posição salva mais recente ou, sem nenhuma, a
    # primeira pendente. Quem já concluiu o curso recomeça da primeira aula.
    def resume_lesson
      return course.first_lesson if completed?

      last = progresses.pending.order(updated_at: :desc, id: :desc).first
      last&.lesson || pending_lessons.first || course.first_lesson
    end

    def progress = Progress.new(completed: completed_lesson_ids.size, total: course.lessons.count)

    def completed_lesson_ids = progresses.completed.pluck(:lesson_id)

    # A próxima pendente depois desta na ordem do curso, dando a volta até o começo.
    def next_lesson_after(lesson)
      pending = pending_lessons.ids
      lessons = course.lessons.to_a

      lessons.rotate(lessons.index(lesson) + 1).find { it.id.in?(pending) }
    end

    # Só na primeira vez: uma aula nova, ou concluir de novo, não muda a data original.
    def complete_if_finished!
      update!(completed_at: Time.current) if completed_at.nil? && pending_lessons.none?
    end

    def pending_lessons = course.lessons.where.not(id: progresses.completed.select(:lesson_id))

    private
      # Só as aulas deste curso: a pessoa pode ter progresso em outros.
      def progresses = LessonProgress.where(user_id:, lesson_id: course.lessons.reorder(nil).select(:id))
  end
end
