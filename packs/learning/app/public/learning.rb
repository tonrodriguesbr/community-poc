# API pública do módulo de cursos.
module Learning
  # Prefixo das tabelas: Learning::Lesson grava em learning_lessons.
  def self.table_name_prefix = "learning_"

  # Regra única de acesso às aulas de um curso: matriculados, instrutores dele e admin.
  def self.course_accessible?(user_id:, course_id:) = Course.accessible_to(user_id).exists?(id: course_id)

  # Os cursos que a pessoa faz, fez ou ensina, sem ordem garantida. O admin tem acesso a todos, mas aqui só
  # vêm os dele: com os dos outros, as conversas da página inicial deixariam de ser sobre o que ele faz.
  def self.course_ids_of(user_id) = Course.joined_by(user_id).ids

  # Se a pessoa tem algum curso para gerir: é admin ou ensina em algum.
  def self.manages_courses?(user_id) = Identity.admin?(user_id) || CourseInstructor.exists?(user_id:)

  # Quem ensina o curso, com ou sem matrícula. Vazio se o curso não existe.
  def self.instructor_ids(course_id) = CourseInstructor.where(course_id:).pluck(:user_id)

  # Onde a pessoa parou, no curso em andamento com a atividade mais recente, ou nil. Um curso
  # arquivado conta; um que ficou sem aulas, não.
  def self.continue_watching(user_id)
    Enrollment.in_progress_of(user_id).each do |enrollment|
      lesson = enrollment.resume_lesson or next
      seconds = LessonProgress.position_of(user_id:, lesson:) if lesson.video?

      lesson_ids, completed_ids = enrollment.course.lessons.ids, enrollment.completed_lesson_ids

      return ContinueWatching.new(course_title: enrollment.course.title, lesson_id: lesson.id,
        lesson_title: lesson.title, position_seconds: seconds&.nonzero?,
        lesson_number: lesson_ids.index(lesson.id) + 1, completed: lesson_ids.map { it.in?(completed_ids) })
    end
    nil
  end

  # O que sugerir a quem não tem curso em andamento, até 2. Começa pelo que a pessoa quer aprender.
  def self.suggested_courses(user_id)
    Course.suggested_to(user_id, topics: Identity.preferences(user_id).learning_topics).map(&:summary)
  end

  # Quantas aulas a pessoa concluiu e quantas decisões respondeu em cada dia do intervalo: { Date => Integer },
  # só com os dias em que há algo.
  def self.activity_counts(user_id:, days:) = ActivityLog.new(user_id:, days:).counts

  # O que a contagem de um dia soma, em Learning::Activity.
  def self.activities(user_id:, day:) = ActivityLog.new(user_id:, days: day..day).to_a

  # Os cursos que existem, sem ordem garantida, também os que não estão publicados.
  def self.courses(ids) = Course.where(id: ids).map(&:summary)

  # As aulas que existem, com o curso de cada uma, sem ordem garantida. Uma aula arquivada não vem, como se
  # não existisse.
  def self.lessons(ids) = Lesson.active.where(id: ids).includes(:section).map(&:summary)

  # Um segundo do vídeo, como no player: 12:34, ou 1:02:30 a partir de uma hora.
  def self.minute(seconds)
    hours, rest = seconds.divmod(3600)
    minutes, seconds = rest.divmod(60)
    hours.zero? ? format("%d:%02d", minutes, seconds) : format("%d:%02d:%02d", hours, minutes, seconds)
  end

  # O curso com esse título, ou nil. Só para o seed: o ID de um curso muda de um banco para outro.
  def self.course_by_title(title) = Course.find_by(title:)&.summary

  # O mesmo para uma aula.
  def self.lesson_by_title(title) = Lesson.active.find_by(title:)&.summary
end
