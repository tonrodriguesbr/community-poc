ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"

# Para os módulos que perguntam a Identity o que a pessoa contou, e não conhecem a conta dela.
module PreferencesTestHelper
  private
    # Dentro do bloco, a pessoa tem estas respostas, e as outras não responderam nada.
    def with_preferences(user_id, **answers)
      original = Identity.method(:preferences)
      nothing = Identity.preferences(nil)
      Identity.define_singleton_method(:preferences) { |id| id == user_id ? nothing.with(**answers) : nothing }
      yield
    ensure
      Identity.define_singleton_method(:preferences, original)
    end
end

# Para Community, que pergunta a Learning quem tem acesso a cada curso e não conhece as matrículas.
# Dentro de cada teste valem só estes cursos: mude @courses para matricular, tirar ou trocar alguém.
module CoursesTestHelper
  FakeCourse = Struct.new(:title, :members, :instructors, :lessons)

  extend ActiveSupport::Concern

  included do
    setup { fake_courses }
    teardown { @original_learning.each { |name, method| Learning.define_singleton_method(name, method) } }
  end

  private
    # As pessoas são só IDs. Cada aula é o ID dela e se tem vídeo.
    def fake_courses
      @courses = {}
      @watching = {}
      @original_learning = %i[ course_accessible? course_ids_of instructor_ids lessons courses continue_watching ].index_with { Learning.method(it) }
      courses, watching = @courses, @watching

      belongs = ->(course, user_id) { user_id && (course.members + course.instructors).include?(user_id) }
      Learning.define_singleton_method(:course_accessible?) { |user_id:, course_id:| courses[course_id] ? !!belongs[courses[course_id], user_id] : false }
      Learning.define_singleton_method(:course_ids_of) { |user_id| courses.select { |_, course| belongs[course, user_id] }.keys }
      Learning.define_singleton_method(:instructor_ids) { |course_id| courses[course_id]&.instructors.to_a }
      Learning.define_singleton_method(:courses) do |ids|
        courses.slice(*ids).map { |id, course| Learning::CourseSummary.new(id:, title: course.title, published: true) }
      end
      Learning.define_singleton_method(:lessons) do |ids|
        courses.flat_map { |course_id, course|
          course.lessons.map { |id, video| Learning::LessonSummary.new(id:, title: "Aula #{id}", course_id:, video:) }
        }.select { it.id.to_s.in?(ids.map(&:to_s)) }
      end
      Learning.define_singleton_method(:continue_watching) do |user_id|
        watching[user_id]&.then { Learning::ContinueWatching.new(course_title: "", lesson_id: it, lesson_title: "", position_seconds: nil) }
      end
    end

    def add_course(id, title: "Curso #{id}", members: [], instructors: [], lessons: {})
      @courses[id] = FakeCourse.new(title, members, instructors, lessons)
    end
end
