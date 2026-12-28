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
    def last_activity_at = [ created_at, every_progress.maximum(:updated_at) ].compact.max

    # Onde a pessoa parou: a aula pendente com a posição salva mais recente ou, sem nenhuma, a
    # primeira pendente. Se aquela aula foi arquivada, a pendente seguinte. Quem já concluiu o curso
    # recomeça da primeira aula.
    def resume_lesson
      return course.first_lesson if completed?

      last = every_progress.pending.order(updated_at: :desc, id: :desc).first&.lesson
      last = next_lesson_after(last) if last&.archived?
      last || pending_lessons.first || course.first_lesson
    end

    def progress = Progress.new(completed: completed_lesson_ids.size, total: course.lessons.count)

    def completed_lesson_ids = progresses.completed.pluck(:lesson_id)

    # A próxima pendente depois desta na ordem do curso, dando a volta até o começo. Esta pode ter sido
    # arquivada agora.
    def next_lesson_after(lesson)
      pending = pending_lessons.includes(:section).to_a
      pending.find { it.after?(lesson) } || pending.first
    end

    # Só na primeira vez: uma aula nova, ou concluir de novo, não muda a data original.
    def complete_if_finished!(by_archiving: false)
      update!(completed_at: Time.current, completed_by_archiving: by_archiving) if completed_at.nil? && pending_lessons.none?
    end

    # Quem ensina tirou aulas do curso, e pode não ter sobrado nenhuma pendente. Guarda se foi por causa de
    # uma arquivada que a pessoa não tinha concluído.
    def complete_if_nothing_left!
      complete_if_finished!(by_archiving: course.every_lesson.archived.where.not(id: completed_ids).exists?)
    end

    # Se o curso só terminou porque esta aula arquivada saiu: ela falta à pessoa e já estava fora quando ele
    # terminou. Uma aula nova, posta e arquivada depois disso, não conta.
    def finished_without?(lesson)
      completed_by_archiving? && lesson.archived_at <= completed_at && every_progress.completed.where(lesson_id: lesson.id).none?
    end

    def reopen! = update!(completed_at: nil, completed_by_archiving: false)

    def pending_lessons = course.lessons.where.not(id: completed_ids)

    private
      def completed_ids = every_progress.completed.select(:lesson_id)

      # Só as aulas deste curso: a pessoa pode ter progresso em outros.
      def progresses = progress_in(course.every_lesson.active)

      # Também o das aulas arquivadas.
      def every_progress = progress_in(course.every_lesson)

      def progress_in(lessons) = LessonProgress.where(user_id:, lesson_id: lessons.select(:id))
  end
end
