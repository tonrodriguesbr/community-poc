require "test_helper"
require_relative "../../course_factory"

# O que o mapa do Início conta e lista em Learning.
class Learning::ActivityLogTest < ActiveSupport::TestCase
  include CourseFactory
  include AccountsTestHelper

  MONDAY = Date.new(2026, 12, 28)
  TUESDAY = MONDAY + 1
  WEEK = MONDAY..(MONDAY + 6)

  setup do
    travel_to at(MONDAY, 10)
    @course = create_course(sections: [ 3 ])
    @lesson, @second, = @course.lessons.to_a
    @lesson.update!(title: "Índices")
    [ ANA, BETO ].each { enroll(it, @course) }
  end

  test "counts a lesson in the day it was completed, in São Paulo" do
    travel_to(at(MONDAY, 23, 59)) { complete(@lesson) }
    travel_to(at(TUESDAY, 0, 1)) { complete(@second) }

    assert_equal({ MONDAY => 1, TUESDAY => 1 }, counts)
    assert_equal [ @lesson.id ], list(MONDAY).map(&:lesson_id)
    assert_equal [ @second.id ], list(TUESDAY).map(&:lesson_id)
  end

  test "completing again does not count again" do
    complete(@lesson)
    travel_to(at(MONDAY + 2, 10)) { complete(@lesson) }

    assert_equal({ MONDAY => 1 }, counts)
    assert_empty list(MONDAY + 2)
  end

  test "a lesson only watched does not count" do
    Learning::LessonProgress.record_position(user_id: ANA, lesson: @lesson, seconds: 90, from: 0, video_id: @lesson.external_video_id)

    assert_empty counts
    assert_empty list(MONDAY)
  end

  test "counts a decision in the day it was answered, with its minute" do
    decision = add_decision(@lesson, minute: "7:23")
    add_decision(@lesson, minute: "9:00")
    travel_to(at(TUESDAY, 0, 1)) { choose(ANA, decision) }

    assert_equal({ TUESDAY => 1 }, counts)
    assert_equal [ [ :answered_decision, @lesson.id, "Índices", 443, "7:23", false ] ],
      list(TUESDAY).map { [ it.kind, it.lesson_id, it.title, it.video_second, it.minute, it.archived ] }
  end

  test "lists exactly what it counts" do
    2.times { complete(@course.lessons.to_a[it]) }
    choose(ANA, add_decision(@lesson))

    assert_equal 3, counts[MONDAY]
    assert_equal %i[ completed_lesson completed_lesson answered_decision ], list(MONDAY).map(&:kind)
  end

  test "each person has only their own" do
    [ ANA, BETO ].each { complete(@lesson, user_id: it) }
    choose(BETO, add_decision(@second))

    assert_equal({ MONDAY => 1 }, counts)
    assert_equal({ MONDAY => 2 }, counts(BETO))
    assert_equal [ 1, 2, 0 ], [ ANA, BETO, 99 ].map { list(MONDAY, user_id: it).size }
  end

  test "counts only the days asked for, with the first and the last" do
    complete(@lesson)
    travel_to(at(TUESDAY, 10)) { complete(@second) }

    assert_equal({ MONDAY => 1 }, Learning.activity_counts(user_id: ANA, days: MONDAY..MONDAY))
    assert_equal({ TUESDAY => 1 }, Learning.activity_counts(user_id: ANA, days: TUESDAY..TUESDAY))
    assert_equal({ MONDAY => 1, TUESDAY => 1 }, Learning.activity_counts(user_id: ANA, days: MONDAY..TUESDAY))
  end

  test "an archived lesson stays, and says so" do
    complete(@lesson)
    choose(ANA, add_decision(@lesson))
    @course.archive_lesson(@lesson)

    assert_equal({ MONDAY => 2 }, counts)
    assert_equal [ [ "Índices", true ] ] * 2, list(MONDAY).map { [ it.title, it.archived ] }
  end

  test "a decision archived, or of a video the lesson no longer has, stays without its minute" do
    archived, of_old_video = add_decision(@lesson, minute: "0:30"), add_decision(@second, minute: "0:30")
    [ archived, of_old_video ].each { choose(ANA, it) }
    archived.archive
    @second.revise(title: "Aula", link: "https://youtu.be/_G9wgHlFSQA", external_video_author: "Canal", confirmed_video_id: "_G9wgHlFSQA")

    assert_equal "_G9wgHlFSQA", @second.reload.external_video_id
    assert_equal({ MONDAY => 2 }, counts)
    assert_equal [ [ @lesson.id, nil ], [ @second.id, nil ] ], list(MONDAY).map { [ it.lesson_id, it.minute ] }
  end

  private
    def at(day, hour, minute = 0) = day.in_time_zone.change(hour:, min: minute)

    def complete(lesson, user_id: ANA) = assert(Learning::LessonProgress.complete(user_id:, lesson:))

    def counts(user_id = ANA) = Learning.activity_counts(user_id:, days: WEEK)

    def list(day, user_id: ANA) = Learning.activities(user_id:, day:)
end
