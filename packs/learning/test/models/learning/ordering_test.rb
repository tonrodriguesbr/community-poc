require "test_helper"
require_relative "../../course_factory"

# Mudar de lugar os módulos e as aulas de um curso.
class Learning::OrderingTest < ActiveSupport::TestCase
  include CourseFactory
  include AccountsTestHelper

  setup do
    @course = create_course(sections: [ 3, 2, 0 ])
    @one, @two, @empty = @course.sections.to_a
    @a, @b, @c, @d, @e = @course.lessons.to_a
  end

  # Aulas

  test "a lesson goes before another one, or to the end of the section" do
    assert_equal :moved, move(@c, before: @a)
    assert_equal [ [ @c, @a, @b ], [ @d, @e ], [] ], order

    [ nil, "" ].each do |none|
      assert_equal :moved, move(@c, before: none)
      assert_equal [ [ @a, @b, @c ], [ @d, @e ], [] ], order
      move(@c, before: @a)
    end
  end

  test "a lesson goes to another section of the course, also an empty one" do
    assert_equal :moved, move(@a, to: @two, before: @e)
    assert_equal :moved, move(@b, to: @empty)

    assert_equal [ [ @c ], [ @d, @a, @e ], [ @b ] ], order
    assert_equal [ @c, @d, @a, @e, @b ], @course.lessons.to_a
  end

  test "nothing moves when the reference is not where the page showed it" do
    move(@d, to: @one)
    study(@b)
    archive(@b)
    @course.remove_lesson(@c)
    before = order

    # Em outro módulo, arquivada, removida, ela mesma, de outro curso e que nunca existiu.
    [ @d, @b, @c, @e, create_course.first_lesson, 0, "abc" ].each do |reference|
      assert_equal :changed, move(@e, to: @two, before: reference), reference.inspect
    end
    assert_equal before, order
  end

  test "nothing moves to a section that was removed, and a section of another course does not exist" do
    @course.remove_section(@empty, confirmed: [])

    assert_equal :changed, move(@a, to: @empty)
    assert_equal :changed, @course.move_lesson(@a, section_id: nil)
    assert_raises(ActiveRecord::RecordNotFound) { move(@a, to: create_course.sections.first) }
    assert_equal [ [ @a, @b, @c ], [ @d, @e ] ], order
  end

  test "an archived lesson does not move, and the others move around it without repeating a number" do
    study(@b)
    archive(@b)

    assert_equal :changed, move(@b, before: @a)
    assert_equal :moved, move(@c, before: @a)
    assert_equal :moved, move(@d, to: @one, before: @a)

    assert_equal [ @c, @d, @a ], order.first
    assert_equal [ 1, 2, 3, 4 ], @one.lessons.reload.map(&:position)
    assert_equal 5, @one.next_position
  end

  test "a removed lesson does not move" do
    stale = Learning::Lesson.find(@a.id)
    @course.remove_lesson(@a)

    assert_raises(ActiveRecord::RecordNotFound) { move(stale, before: @b) }
  end

  test "a moved lesson keeps the progress, and the next one follows the new order" do
    enrollment = enroll(ANA, @course)
    study(@b)
    complete(@a)
    progress = Learning::LessonProgress.order(:id).map(&:attributes)

    move(@a, to: @two, before: @d)

    assert_equal progress, Learning::LessonProgress.order(:id).map(&:attributes)
    assert_equal @d, enrollment.reload.next_lesson_after(@a.reload)
    [ @b, @c, @d, @e ].each { complete(it) }
    finished = enrollment.reload.completed_at
    move(@e, to: @empty)
    assert_equal finished, enrollment.reload.completed_at
  end

  test "a section without its last lesson leaves the course of the students" do
    [ @d, @e ].each { move(it, to: @empty) }

    assert_equal [ @two ], @course.empty_sections.to_a
  end

  # Módulos

  test "a section goes before another one, or to the end, with its lessons" do
    assert_equal :moved, @course.move_section(@two, before: @one.id.to_s)
    assert_equal [ @d, @e, @a, @b, @c ], @course.lessons.to_a

    assert_equal :moved, @course.move_section(@two, before: "")
    assert_equal [ @one, @empty, @two ], @course.sections.reload.to_a
    assert_equal [ 1, 2, 3 ], @course.sections.map(&:position)
  end

  test "no section moves when the reference was removed, and one of another course does not exist" do
    @course.remove_section(@empty, confirmed: [])

    [ @empty.id, @one.id, "abc" ].each { assert_equal :changed, @course.move_section(@one, before: it), it.inspect }
    assert_raises(ActiveRecord::RecordNotFound) { @course.move_section(@one, before: create_course.sections.first.id) }
    assert_raises(ActiveRecord::RecordNotFound) { @course.move_section(@empty) }
    assert_equal [ @one, @two ], @course.sections.reload.to_a
  end

  private
    def move(lesson, to: @one, before: nil) = @course.move_lesson(lesson, section_id: to.id, before: before.try(:id) || before)

    # As aulas ativas de cada módulo, como estão no banco.
    def order = @course.sections.reload.map { it.active_lessons.to_a }

    def archive(lesson) = @course.archive_lesson(lesson)

    def study(lesson)
      lesson.enrollment_of(ANA) || enroll(ANA, @course)
      Learning::LessonProgress.record_position(user_id: ANA, lesson:, seconds: 10, from: 0, video_id: lesson.external_video_id)
    end

    def complete(lesson) = Learning::LessonProgress.complete(user_id: ANA, lesson:)
end
