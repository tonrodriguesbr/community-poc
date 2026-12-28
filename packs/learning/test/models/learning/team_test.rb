require "test_helper"
require_relative "../../course_factory"

# Trocar quem ensina um curso que já existe.
class Learning::TeamTest < ActiveSupport::TestCase
  include CourseFactory
  include AccountsTestHelper

  setup do
    @admins << ADMIN
    @accounts.push(INSTRUCTOR, OTHER_INSTRUCTOR, ANA, ADMIN)
    @course = create_course
  end

  test "an admin adds an instructor, who manages the course from then on" do
    assert_equal :added, add(OTHER_INSTRUCTOR.to_s)

    assert_equal [ INSTRUCTOR, OTHER_INSTRUCTOR ], team
    assert Learning::Course.manageable_by(OTHER_INSTRUCTOR).exists?(@course.id)
    assert_includes Learning.instructor_ids(@course.id), OTHER_INSTRUCTOR
  end

  test "adding who already teaches changes nothing" do
    assert_equal :added, add(INSTRUCTOR)
    assert_equal [ INSTRUCTOR ], team
  end

  test "who has no account is not added" do
    [ BETO, "", nil, "abc" ].each { assert_equal :unknown, add(it), it.inspect }
    assert_equal [ INSTRUCTOR ], team
  end

  test "a student who starts teaching keeps the enrollment and the progress" do
    enrollment = enroll(ANA, @course)
    Learning::LessonProgress.complete(user_id: ANA, lesson: @course.first_lesson)

    add(ANA)
    assert_equal [ @course.first_lesson.id ], enrollment.reload.completed_lesson_ids
    assert_equal :in_progress, @course.stage_for(ANA)

    remove(ANA)
    assert Learning.course_accessible?(user_id: ANA, course_id: @course.id)
    assert_not Learning.manages_courses?(ANA)
  end

  test "who is removed loses the access at once, without an enrollment" do
    add(OTHER_INSTRUCTOR)

    assert_equal :removed, remove(INSTRUCTOR.to_s)
    assert_equal [ OTHER_INSTRUCTOR ], team
    assert_not Learning.course_accessible?(user_id: INSTRUCTOR, course_id: @course.id)
    assert_empty Learning::Course.manageable_by(INSTRUCTOR)
    assert_empty Learning.instructor_ids(@course.id) & [ INSTRUCTOR ]
  end

  test "the last instructor stays, and removing who does not teach changes nothing" do
    assert_equal :last_instructor, remove(INSTRUCTOR)
    assert_equal :removed, remove(OTHER_INSTRUCTOR)
    assert_equal [ INSTRUCTOR ], team
  end

  test "an admin who leaves the team still has access" do
    add(ADMIN)

    assert_equal :removed, remove(ADMIN)
    assert Learning.course_accessible?(user_id: ADMIN, course_id: @course.id)
  end

  test "for who is not an admin, also an instructor of the course, the team cannot be changed" do
    add(OTHER_INSTRUCTOR)

    [ INSTRUCTOR, ANA, nil ].each do |by|
      assert_raises(ActiveRecord::RecordNotFound, by.inspect) { @course.add_instructor(ANA, by:) }
      assert_raises(ActiveRecord::RecordNotFound, by.inspect) { @course.remove_instructor(OTHER_INSTRUCTOR, by:) }
    end
    assert_equal [ INSTRUCTOR, OTHER_INSTRUCTOR ], team
  end

  private
    def add(user_id) = @course.add_instructor(user_id, by: ADMIN)

    def remove(user_id) = @course.remove_instructor(user_id, by: ADMIN)

    def team = Learning::CourseInstructor.where(course_id: @course.id).order(:id).pluck(:user_id)
end
