require "test_helper"
require_relative "../../course_factory"

class Learning::EnrollmentTest < ActiveSupport::TestCase
  include CourseFactory

  setup do
    @course = create_course(sections: [ 2, 1 ])
    @first, @second, @third = @course.lessons.to_a
    @enrollment = enroll(ANA, @course)
  end

  test "the database refuses a second enrollment that skips the model" do
    assert_raises(ActiveRecord::RecordNotUnique) do
      Learning::Enrollment.insert!({ user_id: ANA, course_id: @course.id })
    end
  end

  test "resumes the pending lesson with the most recent position" do
    watch(@third, at: 3.hours.ago)
    watch(@second, at: 1.hour.ago)
    watch(@first, at: 2.hours.ago)

    assert_equal @second, @enrollment.resume_lesson
  end

  test "resumes the first pending lesson when none has a position" do
    assert_equal @first, @enrollment.resume_lesson

    watch(@first, at: 1.hour.ago, completed: true)
    assert_equal @second, @enrollment.resume_lesson
  end

  test "ignores what was watched in another course and by another person" do
    watch(create_course.first_lesson, at: 1.minute.ago)
    watch(@third, at: 1.minute.ago, user_id: BETO)
    watch(@first, at: 1.minute.ago, user_id: BETO, completed: true)

    assert_equal @first, @enrollment.resume_lesson
  end

  test "a finished course starts over, even with a new pending lesson" do
    @enrollment.update!(completed_at: 1.day.ago)
    watch(@first, at: 1.day.ago, completed: true)

    assert_equal @first, @enrollment.resume_lesson
  end

  # Progresso

  test "progress counts the completed lessons over all lessons of the course" do
    assert_equal [ 0, 3, 0 ], progress

    complete(@first)
    assert_equal [ 1, 3, 33 ], progress

    create_section(@course, lessons: 1, position: 3)
    [ @second, @third ].each { complete(it) }
    assert_equal [ 3, 4, 75 ], progress
  end

  test "progress ignores lessons only started, of another course and of another person" do
    watch(@first, at: 1.hour.ago)
    other = create_course
    enroll(ANA, other)
    complete(other.first_lesson)
    enroll(BETO, @course)
    complete(@second, user_id: BETO)

    assert_equal [ 0, 3, 0 ], progress
  end

  test "progress of a course without lessons is zero" do
    assert_equal 0, enroll(ANA, create_course(sections: [])).progress.percent
  end

  test "the next lesson is the pending one after this, across sections" do
    complete(@second)
    assert_equal @third, @enrollment.next_lesson_after(@second)

    complete(@first)
    assert_equal @third, @enrollment.next_lesson_after(@first)
  end

  test "after the last lesson, the next one is the first still pending" do
    [ @first, @third ].each { complete(it) }

    assert_equal @second, @enrollment.next_lesson_after(@third)
  end

  test "completing the last pending lesson completes the course" do
    [ @first, @third ].each { complete(it) }
    assert_not @enrollment.reload.completed?

    complete(@second)
    assert @enrollment.reload.completed?
    assert_nil @enrollment.next_lesson_after(@second)
  end

  test "a new lesson keeps the course completed, with the original date" do
    original = 2.days.ago.change(usec: 0)
    travel_to(original) { [ @first, @second, @third ].each { complete(it) } }
    added = create_lesson(@course.sections.last, position: 2)

    assert_equal [ 3, 4, 75 ], progress
    assert_equal original, @enrollment.reload.completed_at

    complete(added)
    assert_equal original, @enrollment.reload.completed_at
  end

  private
    def complete(lesson, user_id: ANA) = assert(Learning::LessonProgress.complete(user_id:, lesson:))

    def progress = @enrollment.progress.then { [ it.completed, it.total, it.percent ] }

    def watch(lesson, at:, user_id: ANA, completed: false)
      Learning::LessonProgress.create!(user_id:, lesson:, position_seconds: 90, updated_at: at,
        completed_at: (at if completed))
    end
end
