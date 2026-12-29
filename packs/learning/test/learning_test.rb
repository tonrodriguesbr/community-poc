require "test_helper"
require_relative "course_factory"

class LearningTest < ActiveSupport::TestCase
  include CourseFactory
  include PreferencesTestHelper
  include AccountsTestHelper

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

  test "an admin has access to every course, in any state, without an enrollment" do
    @admins << ADMIN

    [ @course, create_course(status: "draft"), create_course(status: "archived") ].each do |course|
      assert Learning.course_accessible?(user_id: ADMIN, course_id: course.id), course.status
    end
    assert_equal false, Learning.course_accessible?(user_id: ADMIN, course_id: 0)
  end

  test "the courses of an admin are only the ones they do or teach" do
    @admins << ADMIN
    assert_empty Learning.course_ids_of(ADMIN)

    doing, taught = create_course(title: "Fazendo"), create_course(title: "Ensina", instructors: [ ADMIN ])
    enroll(ADMIN, doing)
    assert_equal [ doing.id, taught.id ], Learning.course_ids_of(ADMIN).sort
  end

  test "admins and instructors manage courses, and nobody else" do
    @admins << ADMIN
    enroll(ANA, @course)

    [ ADMIN, INSTRUCTOR ].each { assert_equal true, Learning.manages_courses?(it) }
    [ ANA, OTHER_INSTRUCTOR, nil ].each { assert_equal false, Learning.manages_courses?(it), it.inspect }

    @course.course_instructors.create!(user_id: BETO)
    @course.course_instructors.find_by!(user_id: INSTRUCTOR).destroy
    assert_equal false, Learning.manages_courses?(INSTRUCTOR)
  end

  test "the courses of a person are the ones they have access to, by the same rule" do
    doing, finished, taught = %w[ Fazendo Feito Ensina ].map { create_course(title: it) }
    enroll(ANA, doing)
    enroll(ANA, finished).update!(completed_at: Time.current)
    finished.archived!
    taught.update!(status: "draft")
    taught.course_instructors.create!(user_id: ANA)
    enroll(ANA, taught)
    enroll(BETO, @course)

    assert_equal [ doing, finished, taught ].map(&:id), Learning.course_ids_of(ANA).sort
    assert_equal [ @course.id ], Learning.course_ids_of(BETO)
    assert_empty Learning.course_ids_of(nil)
    Learning::Course.find_each do |course|
      assert_equal course.id.in?(Learning.course_ids_of(ANA)), Learning.course_accessible?(user_id: ANA, course_id: course.id)
    end
  end

  test "tells who teaches a course, and only that one" do
    create_course(title: "Rails", instructors: [ OTHER_INSTRUCTOR ])
    enroll(ANA, @course)
    @course.course_instructors.create!(user_id: BETO)

    assert_equal [ BETO, INSTRUCTOR ], Learning.instructor_ids(@course.id).sort
    assert_empty Learning.instructor_ids(0)
  end

  test "brings the lessons asked for, with their course and whether they have a video" do
    video, text = @course.lessons.to_a
    text.update!(title: "Leitura", kind: "text", body: "Texto")
    other = create_course(title: "Rails").first_lesson

    assert_equal [ [ video.id, "Aula", @course.id, true, "dQw4w9WgXcQ" ], [ text.id, "Leitura", @course.id, false, nil ],
      [ other.id, "Aula", other.course.id, true, "dQw4w9WgXcQ" ] ],
      Learning.lessons([ other.id, 0, text.id, video.id ]).sort_by(&:id).map { it.to_h.values }
    assert_empty Learning.lessons([])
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

  # Continuar

  test "continues in the lesson where the person stopped, at the saved second" do
    enroll(ANA, @course)
    lesson = @course.lessons.second
    watch(lesson, 754)

    assert_equal Learning::ContinueWatching.new(course_title: "PostgreSQL", lesson_id: lesson.id,
      lesson_title: "Aula", position_seconds: 754, lesson_number: 2, completed: [ false, false ]), Learning.continue_watching(ANA)
  end

  test "tells the place of the lesson in the course, and which lessons are completed" do
    course = create_course(sections: [ 1, 3 ])
    enroll(ANA, course)
    enroll(BETO, course)
    first, second, third, fourth = course.lessons.to_a
    complete(first)
    complete(fourth, user_id: BETO)
    assert_equal [ second.id, 2, 4, [ true, false, false, false ] ], place_of(ANA)

    complete(third)
    watch(second, 30)
    assert_equal [ second.id, 2, 4, [ true, false, true, false ] ], place_of(ANA)
  end

  test "an archived lesson does not count in the place nor in the total" do
    course = create_course(sections: [ 4 ])
    enroll(ANA, course)
    first, second, third, = course.lessons.to_a
    complete(first)
    watch(second, 30)
    course.archive_lesson(first)
    assert_equal [ second.id, 1, 3, [ false, false, false ] ], place_of(ANA)

    course.archive_lesson(second)
    assert_equal [ third.id, 1, 2, [ false, false ] ], place_of(ANA)
  end

  test "shows a segment for each lesson up to twelve, and then how much is completed" do
    assert progress_of(12).segmented?
    assert_not progress_of(13).segmented?
    assert_equal [ 0, 33, 66 ], [ 0, 1, 2 ].map { progress_of(3, completed: it).percent }
  end

  test "finds a lesson by its title, with its course" do
    lesson = @course.first_lesson
    lesson.update!(title: "Só esta")

    assert_equal Learning::LessonSummary.new(id: lesson.id, title: "Só esta", course_id: @course.id, video: true,
      external_video_id: "dQw4w9WgXcQ"), Learning.lesson_by_title("Só esta")
    assert_nil Learning.lesson_by_title("Outra")
  end

  test "an archived lesson does not exist for the other modules, until it is restored" do
    lesson = @course.first_lesson
    lesson.update!(title: "Só esta")
    enroll(ANA, @course)
    watch(lesson, 10)
    @course.archive_lesson(lesson)

    assert_empty Learning.lessons([ lesson.id ])
    assert_nil Learning.lesson_by_title("Só esta")

    @course.restore_lesson(lesson)
    assert_equal [ lesson.id ], Learning.lessons([ lesson.id ]).map(&:id)
    assert_equal lesson.id, Learning.lesson_by_title("Só esta").id
  end

  test "shows the minute like the player, with hours only when there are any" do
    assert_equal [ "12:34", "1:02:30", "0:05", "59:59", "1:00:00", nil ],
      [ 754, 3_750, 5, 3_599, 3_600, nil ].map { minute_of(it) }
    assert_equal [ "0:00", "12:34", "24:00:00" ], [ 0, 754, 86_400 ].map { Learning.minute(it) }
  end

  test "has no minute in a lesson not watched yet, nor in a text one" do
    enroll(ANA, @course)
    assert_nil Learning.continue_watching(ANA).position_seconds

    lesson = @course.first_lesson
    lesson.update!(kind: "text", body: "Texto")
    watch(lesson, 90)
    assert_equal lesson.id, Learning.continue_watching(ANA).lesson_id
    assert_nil Learning.continue_watching(ANA).position_seconds
  end

  test "among courses in progress, continues the one with the latest activity of any kind" do
    rails = create_course(title: "Rails")
    travel_to(3.days.ago) { enroll(ANA, @course) }
    travel_to(2.days.ago) { enroll(ANA, rails) }
    assert_equal "Rails", Learning.continue_watching(ANA).course_title

    travel_to(1.day.ago) { watch(@course.first_lesson, 30) }
    assert_equal "PostgreSQL", Learning.continue_watching(ANA).course_title

    travel_to(1.hour.ago) { Learning::LessonProgress.complete(user_id: ANA, lesson: rails.first_lesson) }
    assert_equal "Rails", Learning.continue_watching(ANA).course_title
  end

  test "the activity of another person does not choose the course" do
    rails = create_course(title: "Rails")
    travel_to(2.days.ago) { enroll(ANA, @course); enroll(BETO, @course) }
    travel_to(1.day.ago) { enroll(ANA, rails) }
    watch(@course.first_lesson, 30, user_id: BETO)

    assert_equal "Rails", Learning.continue_watching(ANA).course_title
  end

  test "continues an archived course, and never a finished one or one without lessons" do
    enrollment = enroll(ANA, @course)
    @course.archived!
    enroll(ANA, create_course(title: "Vazio", sections: []))
    assert_equal "PostgreSQL", Learning.continue_watching(ANA).course_title

    enrollment.update!(completed_at: Time.current)
    assert_nil Learning.continue_watching(ANA)
    assert_nil Learning.continue_watching(BETO)
  end

  # Sugerir

  test "suggests the first two published courses, in the order of the catalog" do
    create_course(title: "Água")
    create_course(title: "Banco")
    create_course(title: "Abacate", status: "draft")
    create_course(title: "Abelha").archived!

    assert_equal [ "Água", "Banco" ], suggested_to(ANA)
  end

  test "does not suggest what the person is doing, finished or teaches" do
    doing, finished = create_course(title: "Fazendo"), create_course(title: "Feito")
    create_course(title: "Ensina", instructors: [ ANA ])
    enroll(ANA, doing)
    enroll(ANA, finished).update!(completed_at: Time.current)
    enroll(BETO, @course)

    assert_equal [ "PostgreSQL" ], suggested_to(ANA)

    enroll(ANA, @course)
    assert_empty suggested_to(ANA)
  end

  test "suggests first the topics the person wants to learn, each group in the order of the catalog" do
    @course.destroy
    create_course(title: "A")
    create_course(title: "B", topic: "postgresql")
    create_course(title: "C", topic: "rails")

    { %w[ rails ] => %w[ C A ], %w[ rails postgresql ] => %w[ B C ], %w[ testing ] => %w[ A B ], [] => %w[ A B ] }.each do |learn, titles|
      with_preferences(ANA, learning_topics: learn) do
        assert_equal titles, suggested_to(ANA), learn.inspect
        assert_equal %w[ A B ], suggested_to(BETO)
      end
    end
  end

  test "a course of the right topic is still not suggested to who is doing, finished or teaches it" do
    @course.destroy
    create_course(title: "A")
    create_course(title: "Ensina", topic: "rails", instructors: [ ANA ])
    enroll(ANA, create_course(title: "Fazendo", topic: "rails"))
    enroll(ANA, create_course(title: "Feito", topic: "rails")).update!(completed_at: Time.current)
    create_course(title: "Rascunho", topic: "rails", status: "draft")

    assert_equal %w[ A ], Learning::Course.suggested_to(ANA, topics: %w[ rails ]).map(&:title)
  end

  private
    def suggested_to(user_id) = Learning.suggested_courses(user_id).map(&:title)

    def place_of(user_id) = Learning.continue_watching(user_id).then { [ it.lesson_id, it.lesson_number, it.lessons_count, it.completed ] }

    def progress_of(lessons, completed: 0)
      Learning::ContinueWatching.new(course_title: "", lesson_id: 1, lesson_title: "", position_seconds: nil,
        lesson_number: 1, completed: Array.new(lessons) { it < completed })
    end

    def minute_of(position_seconds)
      Learning::ContinueWatching.new(course_title: "", lesson_id: 1, lesson_title: "", position_seconds:,
        lesson_number: 1, completed: [ false ]).minute
    end

    def complete(lesson, user_id: ANA) = assert(Learning::LessonProgress.complete(user_id:, lesson:))

    def watch(lesson, seconds, user_id: ANA)
      assert_equal :saved, Learning::LessonProgress.record_position(user_id:, lesson:, seconds:, from: 0, video_id: lesson.external_video_id)
    end
end
