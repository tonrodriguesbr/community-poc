module Learning
  class Enrollment < ApplicationRecord
    belongs_to :course

    validates :user_id, presence: true

    def completed? = completed_at.present?

    # Onde a pessoa parou: a aula pendente com a posição salva mais recente ou, sem nenhuma, a
    # primeira pendente. Quem já concluiu o curso recomeça da primeira aula.
    def resume_lesson
      return course.first_lesson if completed?

      last = progresses.pending.order(updated_at: :desc, id: :desc).first
      last&.lesson || pending_lessons.first || course.first_lesson
    end

    def pending_lessons = course.lessons.where.not(id: progresses.completed.select(:lesson_id))

    private
      # Só as aulas deste curso: a pessoa pode ter progresso em outros.
      def progresses = LessonProgress.where(user_id:, lesson_id: course.lessons.reorder(nil).select(:id))
  end
end
