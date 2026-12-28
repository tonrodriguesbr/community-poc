require "test_helper"
require_relative "../../course_factory"

# Dois envios ao mesmo tempo, cada um na sua conexão. Sem a transação que envolve os outros testes,
# porque uma conexão não vê o que a outra ainda não confirmou.
class Learning::ConcurrencyTest < ActiveSupport::TestCase
  include CourseFactory
  include AccountsTestHelper

  self.use_transactional_tests = false

  setup { @course = create_course(sections: [ 2 ]) }

  teardown do
    [ Learning::LessonProgress, Learning::Enrollment, Learning::Lesson, Learning::Section,
      Learning::CourseInstructor, Learning::Course ].each(&:delete_all)
  end

  test "starting the course twice at once creates one enrollment and opens the lesson in both" do
    lessons = while_uncommitted(-> { @course.start(ANA) }) { Learning::Course.find(@course.id).start(ANA) }

    assert_equal [ @course.first_lesson ] * 2, lessons
    assert_equal 1, @course.enrollments.count
  end

  test "the same course form sent twice at once creates one course" do
    @admins << ADMIN
    @accounts << INSTRUCTOR
    token = SecureRandom.uuid
    create = ->(title) { Learning::Course.create_by(ADMIN, token:, title:, description: "", topic: "", instructor_ids: [ "10" ]) }

    first, second = while_uncommitted(-> { create.("Um") }) { create.("Dois") }

    assert_equal first, second
    assert_equal [ "Dois" ], Learning::Course.where(submission_token: token).pluck(:title)
  end

  test "a course does not go back to draft while someone starts it" do
    results = while_uncommitted(-> { @course.start(ANA) }) { Learning::Course.find(@course.id).unpublish }

    assert_equal :enrolled, results.last
    assert_predicate @course.reload, :published?
    assert_equal [ ANA ], @course.enrollments.pluck(:user_id)
  end

  test "nobody starts a course while it goes back to draft" do
    results = while_uncommitted(-> { @course.unpublish }) { Learning::Course.find(@course.id).start(ANA) }

    assert_equal :draft, results.first
    assert_predicate @course.reload, :draft?
    assert_empty @course.enrollments
  end

  test "publishing twice at once publishes" do
    @course.draft!

    assert_equal [ :published, :published ],
      while_uncommitted(-> { @course.publish }) { Learning::Course.find(@course.id).publish }
  end

  test "two people adding at once keep both sections and both lessons, in an order that does not change" do
    add_section = ->(title) { Learning::Course.find(@course.id).add_section(title:) }
    while_uncommitted(-> { add_section.("Um") }) { add_section.("Dois") }
    assert_equal [ [ "Um", 2 ], [ "Dois", 3 ] ], @course.reload.sections.last(2).map { [ it.title, it.position ] }

    section = @course.sections.first
    add_lesson = ->(title) { Learning::Section.find(section.id).add_lesson(kind: "text", title:, body: "Texto") }
    while_uncommitted(-> { add_lesson.("Um") }) { add_lesson.("Dois") }
    assert_equal [ [ "Um", 3 ], [ "Dois", 4 ] ], section.reload.lessons.last(2).map { [ it.title, it.position ] }
  end

  test "the same lesson form sent twice at once creates one lesson" do
    section, token = @course.sections.first, SecureRandom.uuid
    add = ->(title) { Learning::Section.find(section.id).add_lesson(token:, kind: "text", title:, body: "Texto") }

    first, second = while_uncommitted(-> { add.("Um") }) { add.("Dois") }

    assert_equal first, second
    assert_equal [ "Dois" ], Learning::Lesson.where(submission_token: token).pluck(:title)
  end

  test "two first positions at once keep one record" do
    lesson = @course.first_lesson
    enroll(ANA, @course)
    save = ->(seconds) { Learning::LessonProgress.record_position(user_id: ANA, lesson:, seconds:, from: 0) }

    results = while_uncommitted(-> { save.(10) }) { save.(12) }

    assert_equal [ :saved, :saved ], results
    assert_equal [ 12 ], Learning::LessonProgress.where(user_id: ANA).pluck(:position_seconds)
  end

  test "a first position and a completion at once keep one record with both" do
    lesson = @course.first_lesson
    enroll(ANA, @course)

    while_uncommitted(-> { Learning::LessonProgress.complete(user_id: ANA, lesson:) }) do
      Learning::LessonProgress.record_position(user_id: ANA, lesson:, seconds: 12, from: 0)
    end

    progress = Learning::LessonProgress.where(user_id: ANA).sole
    assert_equal 12, progress.position_seconds
    assert progress.completed?
  end

  test "completing the last two lessons at once completes the course" do
    enrollment = enroll(ANA, @course)
    first, second = @course.lessons.to_a

    while_uncommitted(-> { Learning::LessonProgress.complete(user_id: ANA, lesson: first) }) do
      Learning::LessonProgress.complete(user_id: ANA, lesson: Learning::Lesson.find(second.id))
    end

    assert enrollment.reload.completed?
  end

  private
    # Roda o bloco enquanto first já gravou, mas ainda não confirmou. É o pior momento para ele.
    def while_uncommitted(first, &block)
      second = nil
      result = ApplicationRecord.transaction do
        first.call.tap do
          second = Thread.new { ApplicationRecord.connection_pool.with_connection(&block) }
          wait_until_blocked
        end
      end

      [ result, second.value ]
    end

    def wait_until_blocked
      100.times do
        waiting = ApplicationRecord.uncached do
          ApplicationRecord.connection.select_value("SELECT COUNT(*) FROM pg_locks WHERE NOT granted")
        end
        return if waiting.positive?
        sleep 0.02
      end
      flunk "The second request never waited for the first"
    end
end
