# API pública do módulo de cursos.
module Learning
  # Prefixo das tabelas: Learning::Lesson grava em learning_lessons.
  def self.table_name_prefix = "learning_"

  # Regra única de acesso às aulas de um curso: matriculados e instrutores dele.
  def self.course_accessible?(user_id:, course_id:)
    return false if user_id.nil?

    Enrollment.exists?(user_id:, course_id:) || CourseInstructor.exists?(user_id:, course_id:)
  end

  # Os cursos que existem, sem ordem garantida, também os que não estão publicados.
  def self.courses(ids) = Course.where(id: ids).map(&:summary)

  # O curso com esse título, ou nil. Só para o seed: o ID de um curso muda de um banco para outro.
  def self.course_by_title(title) = Course.find_by(title:)&.summary
end
