module Learning
  class Course < ApplicationRecord
    # Quantos cabem em Sua semana, que não rola.
    SUGGESTIONS = 2

    enum :status, %w[ draft published archived ].index_by(&:itself), default: "draft", validate: true

    has_many :course_instructors, -> { order(:id) }, dependent: :destroy
    has_many :sections, -> { order(:position, :id) }, dependent: :destroy
    has_many :enrollments

    validates :title, presence: true
    validates :topic, inclusion: { in: -> { Identity.topics.map(&:key) } }, allow_nil: true
    # Pelo menos um. O banco não garante isso sozinho.
    validates :course_instructors, presence: true

    # A ordem do ICU ignora maiúsculas e acentos: "Água" vem antes de "Banco".
    scope :in_catalog_order, -> { order(Arel.sql(%(learning_courses.title COLLATE "pt-BR-x-icu")), :id) }

    scope :catalog, -> {
      published.left_joins(sections: :lessons).group(:id)
        .select("learning_courses.*, COUNT(learning_lessons.id) AS lessons_count")
        .in_catalog_order
    }

    # Rascunho, só para os instrutores dele; arquivado, também para quem já está matriculado.
    scope :visible_to, ->(user_id) {
      if user_id
        published
          .or(where(id: CourseInstructor.where(user_id:).select(:course_id)))
          .or(archived.where(id: Enrollment.where(user_id:).select(:course_id)))
      else
        published
      end
    }

    # Quem pode ver as aulas: matriculados, também com o curso concluído ou arquivado, e instrutores.
    scope :accessible_to, ->(user_id) {
      user_id ? where(id: Enrollment.where(user_id:).select(:course_id)).or(where(id: CourseInstructor.where(user_id:).select(:course_id))) : none
    }

    # Para quem não tem curso em andamento: primeiro os dos assuntos que a pessoa quer aprender e, em
    # cada grupo, na ordem do catálogo. Sem os que ela já fez ou ensina.
    scope :suggested_to, ->(user_id, topics: []) {
      published.where.not(id: Enrollment.where(user_id:).select(:course_id))
        .where.not(id: CourseInstructor.where(user_id:).select(:course_id))
        .order(Arel.sql("CASE WHEN learning_courses.topic IN (?) THEN 0 ELSE 1 END", topics)).in_catalog_order
        .limit(SUGGESTIONS)
    }

    # Todas as aulas, na ordem em que a pessoa as faz.
    def lessons = Lesson.in_course_order.merge(Section.where(course_id: id))

    def first_lesson = lessons.first

    def summary = CourseSummary.new(id:, title:, published: published?)

    def instructor_ids = course_instructors.map(&:user_id)

    def taught_by?(user_id) = CourseInstructor.exists?(course_id: id, user_id:)

    def enrollment_of(user_id) = (enrollments.find_by(user_id:) if user_id)

    # Em que ponto do curso a pessoa está. Decide o que a página do curso oferece a ela.
    def stage_for(user_id)
      if enrollment = enrollment_of(user_id)
        enrollment.completed? ? :completed : :in_progress
      elsif taught_by?(user_id)
        :teaching
      else
        :available
      end
    end

    # Matricula a pessoa e devolve a aula que ela deve abrir. Instrutor não vira aluno, e só curso
    # publicado aceita matrícula nova. O índice único garante uma só, mesmo com dois envios juntos.
    def start(user_id)
      if enrollment_of(user_id).nil? && published? && first_lesson && !taught_by?(user_id)
        enrollments.find_or_create_by!(user_id:)
      end

      entry_lesson_for(user_id)
    end

    # A aula onde a pessoa parou, ou a primeira para quem não tem matrícula ou já concluiu.
    def entry_lesson_for(user_id) = enrollment_of(user_id)&.resume_lesson || first_lesson
  end
end
