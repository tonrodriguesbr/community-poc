require "test_helper"
require_relative "../../course_factory"

# Publicar um curso e voltar para rascunho.
class Learning::PublishingTest < ActiveSupport::TestCase
  include CourseFactory
  include AccountsTestHelper

  test "publishes a draft that has a lesson" do
    course = create_course(status: "draft", sections: [ 1 ])

    assert_equal :published, course.publish
    assert_includes Learning::Course.catalog, course
    assert_equal course.first_lesson, course.start(ANA)
    assert_predicate course.enrollment_of(ANA), :present?
  end

  test "publishing again changes nothing" do
    course = create_course(sections: [ 1, 0 ])

    assert_no_changes(-> { course.reload.updated_at }) { assert_equal :published, course.publish }
  end

  test "does not publish without a lesson, even confirming the empty sections" do
    [ [], [ 0 ], [ 0, 0 ] ].each do |sections|
      course = create_course(status: "draft", sections:)

      assert_equal :no_lessons, course.publish(confirmed: course.sections.ids)
      assert_predicate course.reload, :draft?
    end
  end

  test "asks before publishing with a section without lessons" do
    course = create_course(status: "draft", sections: [ 0, 1, 0 ])
    first, _, last = course.sections.to_a

    assert_equal [ first, last ], course.empty_sections
    [ [], [ first.id ], [ "", "x", course.sections.second.id ] ].each do |confirmed|
      assert_equal :unconfirmed, course.publish(confirmed:)
      assert_predicate course.reload, :draft?
    end

    assert_equal :published, course.publish(confirmed: [ first.id.to_s, last.id.to_s ])
  end

  test "a confirmed section that got a lesson does not stop the publication" do
    course = create_course(status: "draft", sections: [ 0, 1 ])
    shown = course.empty_sections.ids
    create_lesson(course.sections.first)

    assert_equal :published, course.publish(confirmed: shown)
  end

  test "goes back to draft while nobody enrolled, and only who manages it sees it" do
    course = create_course
    assert_predicate course, :unpublishable?

    assert_equal :draft, course.unpublish
    assert_empty Learning::Course.catalog
    assert_empty Learning::Course.visible_to(ANA)
    assert_equal [ course ], Learning::Course.visible_to(INSTRUCTOR)
    assert_equal :draft, course.unpublish
  end

  test "does not go back to draft after someone enrolled, even who already finished" do
    course = create_course
    enroll(ANA, course).update!(completed_at: 1.year.ago)

    assert_not_predicate course, :unpublishable?
    assert_equal :enrolled, course.unpublish
    assert_predicate course.reload, :published?
  end

  test "an archived course is neither published nor a draft from here" do
    course = create_course(status: "archived")

    assert_equal [ :archived, :archived ], [ course.publish, course.unpublish ]
    assert_not_predicate course, :unpublishable?
    assert_predicate course.reload, :archived?
  end
end
