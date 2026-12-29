require "test_helper"
require_relative "../../course_factory"

class Learning::LessonProgressTest < ActiveSupport::TestCase
  include CourseFactory

  setup do
    @course = create_course
    @lesson = @course.first_lesson
    enroll(ANA, @course)
  end

  # Salvar a posição

  test "keeps only the last position" do
    assert_equal :saved, record(100, from: 0)
    assert_equal :saved, record(110, from: 100)

    assert_equal [ 110 ], Learning::LessonProgress.where(user_id: ANA, lesson: @lesson).pluck(:position_seconds)
    assert_equal 110, position
  end

  test "refuses the position of a video that is not the one of the lesson" do
    record(20, from: 0)

    [ "_G9wgHlFSQA", "", nil, [ "dQw4w9WgXcQ" ] ].each do |video_id|
      # Também de quem partiu de longe: com outro vídeo, não há para onde pular.
      [ 20, 600 ].each { assert_equal :video_changed, record(30, from: it, video_id:), video_id.inspect }
    end
    assert_equal 20, position
  end

  test "a lesson never watched opens at the start and has no record" do
    assert_equal 0, position
    assert_empty Learning::LessonProgress.all
  end

  test "accepts going back in the video" do
    record(600, from: 0)

    assert_equal :saved, record(100, from: 600)
    assert_equal 100, position
  end

  test "accepts whole seconds from 0 to 24 hours, as the browser sends them" do
    [ "0", "86400", 90 ].each do |seconds|
      Learning::LessonProgress.delete_all

      assert_equal :saved, record(seconds, from: "0"), seconds.inspect
      assert_equal seconds.to_i, position
    end
  end

  test "refuses what is not a position and keeps the one before" do
    record(20, from: 0)

    [ "-1", "abc", "", nil, "99999999999", "86401", "1.5", "1_0", " 1", "1\n", [ "1" ], { "a" => "1" } ].each do |value|
      assert_equal :invalid, record(value, from: 20), value.inspect
      assert_equal :invalid, record(25, from: value), value.inspect
    end
    assert_equal 20, position
  end

  test "reads the second of an address, and ignores what is not a position" do
    assert_equal [ 0, 754, 86_400 ], [ "0", "754", "86400" ].map { Learning::LessonProgress.parse_position(it) }
    [ nil, "", "-1", "86401", "12:34", "1.5", [ "1" ], { "a" => "1" } ].each do |value|
      assert_nil Learning::LessonProgress.parse_position(value), value.inspect
    end
  end

  # Quem pode

  test "refuses who is not enrolled and saves nothing" do
    [ INSTRUCTOR, BETO, nil ].each do |user_id|
      assert_equal :forbidden, record(100, from: 0, user_id:), user_id.inspect
    end
    assert_empty Learning::LessonProgress.all
  end

  test "being enrolled in another course is not enough" do
    enroll(BETO, create_course)

    assert_equal :forbidden, record(100, from: 0, user_id: BETO)
  end

  test "one person does not change the position of another" do
    enroll(BETO, @course)
    record(100, from: 0)
    record(20, from: 0, user_id: BETO)

    assert_equal 100, position
    assert_equal 20, position(user_id: BETO)
  end

  # Página desatualizada

  test "refuses a page that started more than 30 seconds away from the saved position" do
    record(2_000, from: 0)

    [ 1_969, 2_031, 100, 0 ].each do |from|
      assert_equal :stale, record(110, from:), from
    end
    assert_equal 2_000, position
  end

  test "accepts a page that started up to 30 seconds away" do
    [ 1_970, 2_030 ].each do |from|
      Learning::LessonProgress.delete_all
      record(2_000, from: 0)

      assert_equal :saved, record(110, from:), from
      assert_equal 110, position
    end
  end

  test "a stale page leaves no record behind" do
    assert_equal :stale, record(110, from: 100)
    assert_empty Learning::LessonProgress.all
  end

  test "saving the same second still makes the lesson the most recent" do
    other = @course.lessons.second
    travel_to(3.hours.ago) { record(50, from: 0) }
    travel_to(2.hours.ago) { record(50, from: 0, lesson: other) }
    record(50, from: 50)

    assert_equal @lesson, @course.enrollment_of(ANA).resume_lesson
  end

  # Concluir

  test "completing again keeps the original date" do
    original = 2.days.ago.change(usec: 0)
    travel_to(original) { complete }
    complete(ended: true)

    assert_equal original, progress.completed_at
  end

  test "completing keeps the position, and only the end of the video resets it" do
    record(600, from: 0)
    complete
    assert_equal 600, position

    complete(ended: true)
    assert_equal 0, position
  end

  test "watching a completed lesson again changes only the position" do
    complete

    assert_no_changes(-> { progress.completed_at }) { record(90, from: 0) }
    assert_equal 90, position
  end

  test "refuses to complete for who is not enrolled" do
    enroll(BETO, create_course)

    [ INSTRUCTOR, BETO, nil ].each do |user_id|
      assert_equal false, complete(user_id:), user_id.inspect
    end
    assert_empty Learning::LessonProgress.all
  end

  private
    def complete(user_id: ANA, ended: false) = Learning::LessonProgress.complete(user_id:, lesson: @lesson, ended:)

    def progress = Learning::LessonProgress.find_by(user_id: ANA, lesson: @lesson)

    def record(seconds, from:, user_id: ANA, lesson: @lesson, video_id: lesson.external_video_id)
      Learning::LessonProgress.record_position(user_id:, lesson:, seconds:, from:, video_id:)
    end

    def position(user_id: ANA) = Learning::LessonProgress.position_of(user_id:, lesson: @lesson)
end
