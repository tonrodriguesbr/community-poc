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

# Para Learning, que pergunta a Identity quem é admin e quem tem conta. Dentro de cada teste valem só
# estas contas: mude @admins e @accounts, com os IDs.
module AccountsTestHelper
  extend ActiveSupport::Concern

  included do
    setup { fake_accounts }
    teardown { @original_identity.each { |name, method| Identity.define_singleton_method(name, method) } }
  end

  private
    def fake_accounts
      @admins, @accounts = [], []
      @original_identity = %i[ admin? profiles ].index_with { Identity.method(it) }

      admins, accounts = @admins, @accounts
      Identity.define_singleton_method(:admin?) { |user_id| admins.include?(user_id) }
      Identity.define_singleton_method(:profiles) do |ids|
        accounts.select { it.to_s.in?(ids.map(&:to_s)) }
          .map { |id| Identity::Profile.new(id:, name: "Pessoa #{id}", headline: nil, current_work: nil) }
      end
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
    # As pessoas são só IDs. Cada aula é o ID dela e o vídeo: qualquer texto, true se tanto faz, ou false.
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
          course.lessons.map do |id, video|
            external_video_id = video == true ? "video #{id}" : video.presence
            Learning::LessonSummary.new(id:, title: "Aula #{id}", course_id:, video: !!video, external_video_id:)
          end
        }.select { it.id.to_s.in?(ids.map(&:to_s)) }
      end
      Learning.define_singleton_method(:continue_watching) do |user_id|
        watching[user_id]&.then do
          Learning::ContinueWatching.new(course_title: "", lesson_id: it, lesson_title: "", position_seconds: nil,
            lesson_number: 1, completed: [ false ])
        end
      end
    end

    def add_course(id, title: "Curso #{id}", members: [], instructors: [], lessons: {})
      @courses[id] = FakeCourse.new(title, members, instructors, lessons)
    end
end
