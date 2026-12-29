module Learning
  # O catálogo como uma pessoa o vê: um curso em destaque e os outros, na ordem do catálogo. Um visitante, sem
  # user_id, também tem o dele.
  class Showcase
    # stage é :in_progress, :completed ou :available. progress é nil para quem não é matriculado. instructors
    # são perfis de Identity, na ordem em que foram escolhidos.
    Item = Data.define(:course, :instructors, :stage, :progress)

    # highlight é nil para quem já fez, faz ou ensina todos, sem nenhum em andamento. continue é a aula onde a
    # pessoa parou no curso em destaque, ou nil se ele é uma sugestão.
    attr_reader :highlight, :others, :continue

    def initialize(user_id)
      @user_id = user_id
      @courses = Course.catalog.preload(:course_instructors).to_a
      @enrollments = Enrollment.where(user_id:, course_id: @courses.map(&:id)).index_by(&:course_id)
      @profiles = Identity.profiles(@courses.flat_map(&:instructor_ids).uniq).index_by(&:id)

      current = latest_in_progress
      @continue = current&.continue_watching
      highlighted_id = current ? current.course_id : Learning.suggested_courses(user_id).first&.id
      highlighted, others = @courses.partition { it.id == highlighted_id }
      @highlight = highlighted.map { item(it) }.first
      @others = others.map { item(it) }
    end

    def empty? = @courses.empty?

    private
      # Um curso arquivado continua no Início, mas saiu do catálogo: não pode ser o destaque.
      def latest_in_progress
        Enrollment.in_progress_of(@user_id).find { @enrollments.key?(it.course_id) && it.resume_lesson }
      end

      def item(course)
        enrollment = @enrollments[course.id]
        stage = if enrollment.nil? then :available
        elsif enrollment.completed? then :completed
        else :in_progress
        end

        Item.new(course:, stage:, progress: enrollment&.progress, instructors: @profiles.values_at(*course.instructor_ids).compact)
      end
  end
end
