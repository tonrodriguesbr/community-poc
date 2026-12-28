require "test_helper"
require_relative "../../course_factory"

# Dois envios ao mesmo tempo, cada um na sua conexão. Sem a transação que envolve os outros testes,
# porque uma conexão não vê o que a outra ainda não confirmou.
class Learning::ConcurrencyTest < ActiveSupport::TestCase
  include CourseFactory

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
