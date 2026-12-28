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

  private
    def watch(lesson, at:, user_id: ANA, completed: false)
      Learning::LessonProgress.create!(user_id:, lesson:, position_seconds: 90, updated_at: at,
        completed_at: (at if completed))
    end
end
