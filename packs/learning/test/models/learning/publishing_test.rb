require "test_helper"
require_relative "../../course_factory"

# Publicar um curso, voltar para rascunho, arquivar e apagar um rascunho.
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

  test "an archived course does not go back to draft, even without students" do
    course = create_course(status: "archived")

    assert_equal :archived, course.unpublish
    assert_not_predicate course, :unpublishable?
    assert_predicate course.reload, :archived?
  end

  test "archiving takes the course out of the catalog and the suggestions, and closes the enrollments" do
    course = create_course

    assert_equal :archived, course.archive
    assert_empty Learning::Course.catalog
    assert_empty Learning::Course.suggested_to(BETO)
    assert_empty Learning::Course.visible_to(BETO)
    course.start(BETO)
    assert_nil course.enrollment_of(BETO)
    assert_not Learning.courses([ course.id ]).first.published

    assert_no_changes(-> { course.reload.updated_at }) { assert_equal :archived, course.archive }
  end

  test "who was enrolled keeps the lessons, the progress and the next lesson of an archived course" do
    course = create_course(sections: [ 2 ])
    enrollment = enroll(ANA, course)
    first, second = course.lessons.to_a
    Learning::LessonProgress.complete(user_id: ANA, lesson: first)

    course.archive

    assert Learning.course_accessible?(user_id: ANA, course_id: course.id)
    assert_equal second, course.start(ANA)
    assert_equal [ first.id ], enrollment.reload.completed_lesson_ids
    Learning::LessonProgress.complete(user_id: ANA, lesson: second)
    assert_predicate enrollment.reload, :completed?
  end

  test "a draft is not archived" do
    course = create_course(status: "draft")

    assert_equal :draft, course.archive
    assert_predicate course.reload, :draft?
  end

  test "an archived course is published again with the same students, by the rules of the first time" do
    course = create_course(sections: [ 1, 0 ], status: "archived")
    enroll(ANA, course)

    assert_equal :unconfirmed, course.publish(from: "archived")
    assert_equal :published, course.publish(from: "archived", confirmed: course.empty_sections.ids)
    assert_equal [ ANA ], course.enrollments.pluck(:user_id)
    assert_includes Learning::Course.catalog, course

    assert_equal :no_lessons, create_course(sections: [ 0 ], status: "archived").publish(from: "archived")
  end

  test "publishes only from the state the page showed" do
    archived, draft = create_course(status: "archived"), create_course(status: "draft")

    [ "draft", nil, "", "published" ].each { assert_equal :changed, archived.publish(from: it), it.inspect }
    assert_equal :changed, draft.publish(from: "archived")
    assert_equal [ "archived", "draft" ], [ archived, draft ].map { it.reload.status }

    assert_equal :published, create_course.publish(from: "draft")
  end

  # Apagar um rascunho

  test "an admin deletes a draft with everything in it, and nothing else" do
    @admins << ADMIN
    other = create_course(sections: [ 1 ])
    draft = create_course(status: "draft", sections: [ 2, 0 ])

    assert draft.deletable_by?(ADMIN)
    assert_equal :deleted, delete(draft)
    assert_equal [ [ other.id ], other.sections.ids, other.lessons.ids, [ other.id ] ],
      [ Learning::Course.ids, Learning::Section.ids, Learning::Lesson.ids, Learning::CourseInstructor.pluck(:course_id) ]

    empty = create_course(status: "draft", sections: [])
    assert_equal :deleted, delete(empty)
  end

  test "nothing is deleted when the draft is not what the confirmation showed" do
    @admins << ADMIN
    draft = create_course(status: "draft", sections: [ 2, 0 ])
    section_ids, lesson_ids = draft.sections.ids, draft.lessons.ids

    [ [ [], [] ], [ section_ids, lesson_ids.drop(1) ], [ section_ids.drop(1), lesson_ids ], [ section_ids, lesson_ids + [ 0 ] ] ].each do |sections, lessons|
      assert_equal :changed, draft.delete_draft(by: ADMIN, section_ids: sections, lesson_ids: lessons)
    end
    create_lesson(draft.sections.last)
    assert_equal :changed, draft.delete_draft(by: ADMIN, section_ids:, lesson_ids:)
    assert_equal 3, draft.lessons.count
  end

  test "only a draft without students is deleted" do
    @admins << ADMIN
    enrolled = create_course(status: "draft")
    enroll(ANA, enrolled)

    [ create_course, create_course(status: "archived"), enrolled ].each do |course|
      assert_not course.deletable_by?(ADMIN)
      assert_equal :kept, delete(course), course.status
      assert Learning::Course.exists?(course.id)
    end
  end

  test "for who is not an admin, also an instructor of the course, there is no draft to delete" do
    @admins << ADMIN
    draft = create_course(status: "draft")

    [ INSTRUCTOR, ANA, nil ].each do |by|
      assert_not draft.deletable_by?(by)
      assert_raises(ActiveRecord::RecordNotFound, by.inspect) { delete(draft, by:) }
    end
    assert Learning::Course.exists?(draft.id)
  end

  private
    def delete(course, by: ADMIN) = course.delete_draft(by:, section_ids: course.sections.ids, lesson_ids: course.lessons.ids.map(&:to_s))
end
