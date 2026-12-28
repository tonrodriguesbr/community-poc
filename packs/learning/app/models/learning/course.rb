module Learning
  class Course < ApplicationRecord
    include SubmittedOnce

    # Quantos cabem em Sua semana, que não rola.
    SUGGESTIONS = 2

    enum :status, %w[ draft published archived ].index_by(&:itself), default: "draft", validate: true

    has_many :course_instructors, -> { order(:id) }, dependent: :destroy, autosave: true
    has_many :sections, -> { order(:position, :id) }, dependent: :destroy
    has_many :enrollments

    normalizes :title, :description, with: TypedText

    validates :title, presence: true, length: { maximum: 120 }
    validates :description, length: { maximum: 1_000 }
    validates :topic, inclusion: { in: -> { Identity.topics.map(&:key) } }, allow_nil: true
    # Pelo menos um. O banco não garante isso sozinho.
    validates :course_instructors, presence: { message: "Escolha pelo menos um instrutor" }
    validate { errors.add(:course_instructors, "Um dos instrutores não tem conta") if @unknown_instructors.present? }

    # A ordem do ICU ignora maiúsculas e acentos: "Água" vem antes de "Banco".
    scope :in_catalog_order, -> { order(Arel.sql(%(learning_courses.title COLLATE "pt-BR-x-icu")), :id) }

    scope :with_lessons_count, -> {
      left_joins(sections: :active_lessons).group(:id)
        .select("learning_courses.*, COUNT(learning_lessons.id) AS lessons_count")
    }

    scope :catalog, -> { published.with_lessons_count.in_catalog_order }

    # Na Gestão, primeiro o que ainda falta terminar.
    scope :in_management_order, -> { in_order_of(:status, statuses.keys).in_catalog_order }

    # Rascunho, só para os instrutores dele e o admin; arquivado, também para quem já está matriculado.
    scope :visible_to, ->(user_id) {
      if Identity.admin?(user_id)
        all
      elsif user_id
        published
          .or(where(id: CourseInstructor.where(user_id:).select(:course_id)))
          .or(archived.where(id: Enrollment.where(user_id:).select(:course_id)))
      else
        published
      end
    }

    # Quem pode ver as aulas: matriculados, também com o curso concluído ou arquivado, instrutores e admin.
    scope :accessible_to, ->(user_id) { Identity.admin?(user_id) ? all : joined_by(user_id) }

    # Os cursos da própria pessoa, que ela faz, fez ou ensina.
    scope :joined_by, ->(user_id) {
      user_id ? where(id: Enrollment.where(user_id:).select(:course_id)).or(where(id: CourseInstructor.where(user_id:).select(:course_id))) : none
    }

    # Quem monta, corrige e publica: o admin, em todos, e cada instrutor, nos seus. Toda busca da Gestão
    # parte daqui.
    scope :manageable_by, ->(user_id) {
      Identity.admin?(user_id) ? all : where(id: CourseInstructor.where(user_id:).select(:course_id))
    }

    # Só o admin cria um curso e escolhe quem ensina; para os outros, é como se o endereço não existisse. O
    # curso nasce rascunho. Com erro, devolve o curso sem gravar.
    def self.create_by(user_id, instructor_ids:, token: nil, **details)
      raise ActiveRecord::RecordNotFound unless Identity.admin?(user_id)

      submit_once(token) do |course|
        course.describe(**details)
        course.choose_instructors(instructor_ids)
      end
    end

    # Para quem não tem curso em andamento: primeiro os dos assuntos que a pessoa quer aprender e, em
    # cada grupo, na ordem do catálogo. Sem os que ela já fez ou ensina.
    scope :suggested_to, ->(user_id, topics: []) {
      published.where.not(id: Enrollment.where(user_id:).select(:course_id))
        .where.not(id: CourseInstructor.where(user_id:).select(:course_id))
        .order(Arel.sql("CASE WHEN learning_courses.topic IN (?) THEN 0 ELSE 1 END", topics)).in_catalog_order
        .limit(SUGGESTIONS)
    }

    # As aulas do curso, na ordem em que a pessoa as faz. As arquivadas ficam de fora.
    def lessons = every_lesson.active.in_course_order

    # Também as arquivadas, sem ordem garantida.
    def every_lesson = Lesson.joins(:section).merge(Section.where(course_id: id))

    def first_lesson = lessons.first

    def summary = CourseSummary.new(id:, title:, published: published?)

    def instructor_ids = course_instructors.reject(&:marked_for_destruction?).map(&:user_id)

    # Põe um módulo no fim do curso, ou atualiza o que este formulário já criou. Com erro, devolve o módulo
    # sem gravar. A trava dá uma posição a cada um, mesmo com duas pessoas ao mesmo tempo.
    def add_section(title:, token: nil)
      with_lock do
        Section.submit_once(token) do |section|
          section.course ||= self
          raise ActiveRecord::RecordNotFound unless section.course_id == id

          section.position ||= sections.maximum(:position).to_i + 1
          section.title = title
        end
      end
    end

    # O que impede apagar estas aulas, ou nulo: :started, se algum aluno já tem progresso em uma delas, e
    # :last_lesson, se elas são as últimas.
    def removal_obstacle(removed)
      if started?(removed)
        :started
      elsif last_lessons?(removed)
        :last_lesson
      end
    end

    # Se, sem estas aulas, quem está matriculado ficaria com um curso vazio. Um rascunho pode ficar sem aulas.
    def last_lessons?(gone) = !draft? && !gone.all?(&:archived?) && lessons.where.not(id: gone.map(&:id)).none?

    # Apaga a aula. Devolve :removed ou o que a impediu, também :archived: uma aula arquivada só sai com o
    # módulo dela.
    def remove_lesson(lesson)
      with_lock { lesson.reload.archived? ? :archived : remove([ lesson ]) { lesson.destroy! } }
    end

    # Apaga o módulo e as aulas dele, também as arquivadas. confirmed são as aulas que a confirmação mostrou.
    #
    # Devolve :removed, :changed, se as aulas não são mais aquelas, ou o que a impediu.
    def remove_section(section, confirmed:)
      with_lock do
        section.lock!
        next :changed unless same_ids?(section.lessons, confirmed)

        remove(section.lessons) { section.destroy! }
      end
    end

    # Tira do curso uma aula que alguém já começou, sem apagar nada.
    #
    # Devolve :archived, também se já estava, :not_started, se ela pode ser removida, ou :last_lesson.
    def archive_lesson(lesson)
      with_lock { lesson.reload.archived? ? :archived : archive_all([ lesson ], started: [ lesson ]) }
    end

    # Arquiva as aulas de um módulo em que alguém já começou alguma. O módulo fica, sem os alunos o verem.
    # confirmed são as aulas que a confirmação mostrou.
    #
    # Devolve o mesmo que archive_lesson, ou :changed, se as aulas não são mais aquelas.
    def archive_section(section, confirmed:)
      with_lock do
        section.lock!
        next :changed unless same_ids?(section.active_lessons, confirmed)

        archive_all(section.active_lessons, started: section.lessons)
      end
    end

    # Põe de volta uma aula arquivada, no fim do módulo dela, e reabre o curso de quem o concluiu sem ela, enquanto
    # ela estava fora. Trava também as matrículas em andamento: quem termina o curso neste instante ou é
    # reaberto, ou já encontra a aula pendente.
    #
    # Devolve :restored, também se já estava no curso.
    def restore_lesson(lesson)
      with_lock do
        next :restored unless lesson.reload.archived?

        enrolled = enrollments.where(completed_at: [ nil, lesson.archived_at.. ]).order(:id).lock.to_a
        lesson.lock!
        enrolled.select { it.finished_without?(lesson) }.each(&:reopen!)
        lesson.update!(archived_at: nil, position: lesson.section.next_position)
        :restored
      end
    end

    # Põe a aula antes da aula before ou, sem ela, no fim do módulo, que pode ser outro deste curso. O progresso
    # e as perguntas são da aula, e vão com ela.
    #
    # Devolve :moved ou :changed, sem mover nada, se a aula, o módulo ou a referência não estão mais onde a
    # página mostrava.
    def move_lesson(lesson, section_id:, before: nil)
      with_lock do
        section = own_section(section_id)
        next :changed if section.nil? || lesson.reload.archived?

        # As arquivadas não saem do lugar, mas têm o próprio número, para nenhum se repetir.
        ordered = section.lessons.where.not(id: lesson.id).to_a
        place = place_before(before, ordered, among: ordered.reject(&:archived?)) or next :changed

        lesson.update_columns(section_id: section.id)
        renumber(ordered.insert(place, lesson))
        :moved
      end
    end

    # O mesmo para um módulo, que leva as aulas dele.
    def move_section(section, before: nil)
      with_lock do
        section.reload
        next :changed if before.present? && own_section(before).nil?

        ordered = sections.where.not(id: section.id).to_a
        place = place_before(before, ordered) or next :changed

        renumber(ordered.insert(place, section))
        :moved
      end
    end

    # Mostra o curso no catálogo e abre as matrículas, também de novo, depois de arquivado. from é o estado que
    # a página mostrava: quem publica um rascunho não pode trazer de volta o que outra pessoa arquivou.
    # confirmed são os módulos sem aulas que a pessoa já aceitou publicar assim: se outro ficou vazio depois,
    # ela precisa ver.
    #
    # Devolve :published, também se já estava, :changed, :no_lessons ou :unconfirmed.
    def publish(confirmed: [], from: "draft")
      with_lock do
        next :published if published?
        next :changed unless from == status
        next :no_lessons if lessons.none?
        next :unconfirmed if (empty_sections.map { it.id.to_s } - confirmed.map(&:to_s)).any?

        published!
        :published
      end
    end

    # Volta para rascunho. Quem já se matriculou perderia o curso, então só sem nenhuma matrícula.
    #
    # Devolve :draft, também se já estava, :archived ou :enrolled.
    def unpublish
      with_lock do
        next :draft if draft?
        next :archived if archived?
        next :enrolled if enrollments.exists?

        draft!
        :draft
      end
    end

    def unpublishable? = published? && enrollments.none?

    # Tira o curso do catálogo e fecha as matrículas. Quem já é aluno continua com tudo. A trava é a mesma de
    # quem se matricula: ou a pessoa entrou antes, ou não entra mais.
    #
    # Devolve :archived, também se já estava, ou :draft, que não tem alunos e não sai do catálogo.
    def archive
      with_lock do
        next :draft if draft?

        archived! unless archived?
        :archived
      end
    end

    # Apaga um rascunho, com os módulos, as aulas e os vínculos de quem ensina. Só o admin (by); para os outros,
    # é como se o endereço não existisse. section_ids e lesson_ids são o que a confirmação mostrou.
    #
    # Devolve :deleted, :kept, se o curso não é mais um rascunho sem alunos, ou :changed, se o conteúdo é outro.
    def delete_draft(by:, section_ids:, lesson_ids:)
      raise ActiveRecord::RecordNotFound unless Identity.admin?(by)

      with_lock do
        next :kept unless deletable?
        next :changed unless same_ids?(sections, section_ids) && same_ids?(every_lesson, lesson_ids)

        destroy!
        :deleted
      end
    end

    def deletable_by?(user_id) = deletable? && Identity.admin?(user_id)

    # Os que os alunos não veem, também os que só têm aulas arquivadas.
    def empty_sections = sections.where.missing(:active_lessons)

    # Preenche o que a pessoa escreve sobre o curso. Sem assunto é uma escolha válida.
    def describe(title:, description:, topic:) = assign_attributes(title:, description: description.to_s, topic: topic.presence)

    # Troca quem ensina por estas pessoas, na ordem da escolha. Vale ao salvar. Um ID repetido conta uma
    # vez, e um sem conta impede de salvar.
    def choose_instructors(user_ids)
      chosen = user_ids.map(&:to_s).uniq
      known = Identity.profiles(chosen).map { it.id.to_s }
      @unknown_instructors = chosen - known

      course_instructors.each { it.mark_for_destruction unless it.user_id.to_s.in?(chosen) }
      (chosen & known).each { course_instructors.build(user_id: it) unless it.to_i.in?(instructor_ids) }
    end

    # Dá a alguém o acesso de quem ensina este curso, na hora. Só o admin (by) muda a equipe; para os outros, é
    # como se o endereço não existisse. Quem já é aluno continua com a matrícula.
    #
    # Devolve :added, também se a pessoa já ensinava, ou :unknown, se ela não tem conta.
    def add_instructor(user_id, by:)
      change_team(by) do
        next :unknown if Identity.profiles([ user_id ]).none?

        course_instructors.find_or_create_by!(user_id:)
        :added
      end
    end

    # Tira o acesso, na hora. Quem é matriculado continua como aluno. A trava não deixa dois admins tirarem os
    # dois últimos ao mesmo tempo.
    #
    # Devolve :removed, também se a pessoa não ensinava, ou :last_instructor.
    def remove_instructor(user_id, by:)
      change_team(by) do
        link = course_instructors.find_by(user_id:) or next :removed
        next :last_instructor if course_instructors.one?

        course_instructors.destroy(link)
        :removed
      end
    end

    def taught_by?(user_id) = CourseInstructor.exists?(course_id: id, user_id:)

    def enrollment_of(user_id) = (enrollments.find_by(user_id:) if user_id)

    # Em que ponto do curso a pessoa está. Decide o que a página do curso oferece a ela.
    def stage_for(user_id)
      if enrollment = enrollment_of(user_id)
        enrollment.completed? ? :completed : :in_progress
      elsif looks_after?(user_id)
        :teaching
      else
        :available
      end
    end

    # Matricula a pessoa e devolve a aula que ela deve abrir. Instrutor e admin não viram alunos, e só curso
    # publicado aceita matrícula nova. O índice único garante uma só, mesmo com dois envios juntos. A trava
    # não deixa o curso voltar para rascunho no meio.
    def start(user_id)
      if enrollment_of(user_id).nil?
        with_lock { enrollments.find_or_create_by!(user_id:) if published? && first_lesson && !looks_after?(user_id) }
      end

      entry_lesson_for(user_id)
    end

    # Quem vê as aulas sem precisar de matrícula.
    def looks_after?(user_id) = taught_by?(user_id) || Identity.admin?(user_id)

    # A aula onde a pessoa parou, ou a primeira para quem não tem matrícula ou já concluiu.
    def entry_lesson_for(user_id) = enrollment_of(user_id)&.resume_lesson || first_lesson

    private
      def change_team(admin_id, &)
        raise ActiveRecord::RecordNotFound unless Identity.admin?(admin_id)

        with_lock(&)
      end

      def deletable? = draft? && enrollments.none?

      def started?(some_lessons) = LessonProgress.exists?(lesson_id: some_lessons.map(&:id))

      # O módulo com esse ID, ou nulo se ele não existe mais. Com erro se é de outro curso.
      def own_section(section_id)
        section = Section.find_by(id: section_id) or return
        section.course_id == id ? section : raise(ActiveRecord::RecordNotFound)
      end

      # O índice de before na lista ou, sem ele, o do fim. Nulo se before não está mais entre estes.
      def place_before(before, ordered, among: ordered)
        return ordered.size if before.blank?

        reference = among.find { it.id.to_s == before.to_s } and ordered.index(reference)
      end

      def renumber(ordered)
        ordered.each.with_index(1) { |item, position| item.update_columns(position:) unless item.position == position }
      end

      def same_ids?(records, confirmed) = records.map { it.id.to_s }.sort == confirmed.map(&:to_s).uniq.sort

      def remove(removed, &destroy) = take_out(removed, as: :removed, obstacle: -> { removal_obstacle(removed) }, &destroy)

      # started são as aulas em que basta alguém ter progresso para estas serem arquivadas.
      def archive_all(archived, started:)
        obstacle = -> { started?(started) ? (:last_lesson if last_lessons?(archived)) : :not_started }

        take_out(archived, as: :archived, obstacle:) { archived.each { it.update!(archived_at: Time.current) } }
      end

      # Trava as matrículas antes das aulas, na mesma ordem de quem conclui uma aula, para um não esperar pelo
      # outro. Com a aula travada, ninguém começa a ter progresso nela. Quem só tinha estas aulas pendentes
      # terminou o curso. Devolve o obstáculo, conferido com tudo travado, ou as.
      def take_out(gone, as:, obstacle:)
        in_progress = enrollments.where(completed_at: nil).order(:id).lock.to_a
        # Com erro se outra pessoa já apagou alguma.
        Lesson.lock.find(gone.map(&:id).sort)
        found = obstacle.call
        return found if found

        yield
        in_progress.each(&:complete_if_nothing_left!) if lessons.any?
        as
      end
  end
end
