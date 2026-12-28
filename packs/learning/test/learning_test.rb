require "test_helper"
require_relative "course_factory"

class LearningTest < ActiveSupport::TestCase
  include CourseFactory

  setup { @course = create_course }

  test "an enrolled person and an instructor of the course have access" do
    enroll(ANA, @course)

    assert Learning.course_accessible?(user_id: ANA, course_id: @course.id)
    assert Learning.course_accessible?(user_id: INSTRUCTOR, course_id: @course.id)
  end

  test "nobody else has access, not even through another course" do
    enroll(ANA, create_course(instructors: [ OTHER_INSTRUCTOR ]))

    [ ANA, OTHER_INSTRUCTOR, BETO, nil ].each do |user_id|
      assert_equal false, Learning.course_accessible?(user_id:, course_id: @course.id), user_id.inspect
    end
  end

  test "whoever finished the course, or is in an archived one, keeps the access" do
    enroll(ANA, @course).update!(completed_at: Time.current)
    @course.archived!

    assert Learning.course_accessible?(user_id: ANA, course_id: @course.id)
  end

  test "brings the courses asked for, without the ones that do not exist" do
    draft = create_course(title: "Rails", status: "draft")
    create_course(title: "Filas")

    assert_equal [ [ "PostgreSQL", true ], [ "Rails", false ] ],
      Learning.courses([ draft.id, 0, @course.id ]).map { [ it.title, it.published ] }.sort
    assert_empty Learning.courses([])
  end

  test "finds a course by its title, and says whether it is published" do
    assert_equal Learning::CourseSummary.new(id: @course.id, title: "PostgreSQL", published: true),
      Learning.course_by_title("PostgreSQL")

    @course.archived!
    assert_equal false, Learning.course_by_title("PostgreSQL").published
    assert_nil Learning.course_by_title("Rails")
  end
end
