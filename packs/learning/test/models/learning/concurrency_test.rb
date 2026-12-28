require "test_helper"
require_relative "../../course_factory"

# Dois envios ao mesmo tempo, cada um na sua conexão. Sem a transação que envolve os outros testes,
# porque uma conexão não vê o que a outra ainda não confirmou.
class Learning::ConcurrencyTest < ActiveSupport::TestCase
  include CourseFactory
  include AccountsTestHelper

  self.use_transactional_tests = false

  setup { @course = create_course(sections: [ 2 ]) }

  teardown do
    [ Learning::LessonProgress, Learning::Enrollment, Learning::Lesson, Learning::Section,
      Learning::CourseInstructor, Learning::Course ].each(&:delete_all)
  end

  test "starting the course twice at once creates one enrollment and opens the lesson in both" do
    lessons = while_uncommitted(-> { @course.start(ANA) }) { Learning::Course.find(@course.id).start(ANA) }

    assert_equal [ @course.first_lesson ] * 2, lessons
    assert_equal 1, @course.enrollments.count
  end

  test "the same course form sent twice at once creates one course" do
    @admins << ADMIN
    @accounts << INSTRUCTOR
    token = SecureRandom.uuid
    create = ->(title) { Learning::Course.create_by(ADMIN, token:, title:, description: "", topic: "", instructor_ids: [ "10" ]) }

    first, second = while_uncommitted(-> { create.("Um") }) { create.("Dois") }

    assert_equal first, second
    assert_equal [ "Dois" ], Learning::Course.where(submission_token: token).pluck(:title)
  end

  test "a course does not go back to draft while someone starts it" do
    results = while_uncommitted(-> { @course.start(ANA) }) { Learning::Course.find(@course.id).unpublish }

    assert_equal :enrolled, results.last
    assert_predicate @course.reload, :published?
    assert_equal [ ANA ], @course.enrollments.pluck(:user_id)
  end

  test "nobody starts a course while it goes back to draft" do
    results = while_uncommitted(-> { @course.unpublish }) { Learning::Course.find(@course.id).start(ANA) }

    assert_equal :draft, results.first
    assert_predicate @course.reload, :draft?
    assert_empty @course.enrollments
  end

  test "who starts a course while it is archived either got in before or does not get in" do
    results = while_uncommitted(-> { @course.start(ANA) }) { Learning::Course.find(@course.id).archive }
    assert_equal :archived, results.last
    assert_equal [ ANA ], @course.enrollments.pluck(:user_id)

    @course.reload.publish(from: "archived")
    while_uncommitted(-> { @course.archive }) { Learning::Course.find(@course.id).start(BETO) }
    assert_equal [ ANA ], @course.enrollments.pluck(:user_id)
    assert_predicate @course.reload, :archived?
  end

  test "a draft published while an admin deletes it is either gone or whole" do
    @admins << ADMIN
    @course.draft!
    delete = ->(course) { course.delete_draft(by: ADMIN, section_ids: course.sections.ids, lesson_ids: course.lessons.ids) }

    results = while_uncommitted(-> { @course.publish }) { delete.(Learning::Course.find(@course.id)) }
    assert_equal [ :published, :kept ], results
    assert_equal 2, @course.lessons.count

    @course.draft!
    stale = Learning::Course.find(@course.id)
    results = while_uncommitted(-> { delete.(@course) }) do
      stale.publish
    rescue ActiveRecord::RecordNotFound
      :gone
    end
    assert_equal [ :deleted, :gone ], results
  end

  test "publishing twice at once publishes" do
    @course.draft!

    assert_equal [ :published, :published ],
      while_uncommitted(-> { @course.publish }) { Learning::Course.find(@course.id).publish }
  end

  test "two people removing the last two lessons of a published course leave one" do
    first, second = @course.lessons.to_a

    results = while_uncommitted(-> { @course.remove_lesson(first) }) do
      Learning::Course.find(@course.id).remove_lesson(Learning::Lesson.find(second.id))
    end

    assert_equal [ :removed, :last_lesson ], results
    assert_equal [ second ], @course.lessons.to_a
  end

  test "a lesson stays when someone starts it while it is removed" do
    enroll(ANA, @course)
    lesson = @course.first_lesson
    save = -> { Learning::LessonProgress.record_position(user_id: ANA, lesson:, seconds: 10, from: 0, video_id: lesson.external_video_id) }

    results = while_uncommitted(save) { Learning::Course.find(@course.id).remove_lesson(Learning::Lesson.find(lesson.id)) }

    assert_equal [ :saved, :started ], results
    assert_equal 10, Learning::LessonProgress.position_of(user_id: ANA, lesson:)
  end

  test "a lesson stays when it is removed in the middle of a completion" do
    enrollment = enroll(ANA, @course)
    lesson = @course.first_lesson
    removal = nil

    # O que complete faz primeiro é travar a matrícula. Só depois ele precisa da aula.
    completed = ApplicationRecord.transaction do
      enrollment.lock!
      removal = Thread.new do
        ApplicationRecord.connection_pool.with_connection do
          Learning::Course.find(@course.id).remove_lesson(Learning::Lesson.find(lesson.id))
        end
      end
      wait_until_blocked
      Learning::LessonProgress.complete(user_id: ANA, lesson:)
    end

    assert_equal [ true, :started ], [ completed, removal.value ]
  end

  test "a lesson removed while someone saves the position or completes it records nothing" do
    enroll(ANA, @course)
    3.times { create_lesson(@course.sections.first, position: it + 3) }

    [ ->(lesson) { Learning::LessonProgress.record_position(user_id: ANA, lesson:, seconds: 10, from: 0, video_id: lesson.external_video_id) },
      ->(lesson) { Learning::LessonProgress.complete(user_id: ANA, lesson:) } ].each do |study|
      lesson = @course.first_lesson
      stale = Learning::Lesson.find(lesson.id)

      results = while_uncommitted(-> { @course.remove_lesson(lesson) }) do
        study.(stale)
      rescue ActiveRecord::RecordNotFound
        :not_found
      end

      assert_equal [ :removed, :not_found ], results
      assert_empty Learning::LessonProgress.all
    end
  end

  test "the video stays when someone starts the lesson while it is changed" do
    enroll(ANA, @course)
    lesson = @course.first_lesson
    save = -> { Learning::LessonProgress.record_position(user_id: ANA, lesson:, seconds: 10, from: 0, video_id: lesson.external_video_id) }

    _, revised = while_uncommitted(save) do
      Learning::Lesson.find(lesson.id).revise(title: "Outro", link: "https://youtu.be/_G9wgHlFSQA", external_video_author: "Canal")
    end

    assert_not revised
    assert_equal "dQw4w9WgXcQ", lesson.reload.external_video_id
  end

  test "a position of the old video does not land on the new one while it is swapped" do
    enroll(ANA, @course)
    lesson = @course.first_lesson
    save = -> { Learning::LessonProgress.record_position(user_id: ANA, lesson: Learning::Lesson.find(lesson.id), seconds: 20, from: 10, video_id: "dQw4w9WgXcQ") }
    save.()

    swapped, saved = while_uncommitted(-> {
      lesson.revise(title: "Outro", link: "youtu.be/_G9wgHlFSQA", external_video_author: "Canal", confirmed_video_id: "_G9wgHlFSQA")
    }) { save.() }

    assert_equal [ true, :video_changed ], [ swapped, saved ]
    assert_equal 0, Learning::LessonProgress.position_of(user_id: ANA, lesson:)
  end

  test "completing the other lesson while the last pending one is removed completes the course" do
    enrollment = enroll(ANA, @course)
    first, second = @course.lessons.to_a

    results = while_uncommitted(-> { Learning::LessonProgress.complete(user_id: ANA, lesson: first) }) do
      Learning::Course.find(@course.id).remove_lesson(Learning::Lesson.find(second.id))
    end

    assert_equal [ true, :removed ], results
    assert_predicate enrollment.reload, :completed?
  end

  test "completing the other lesson while the last pending one is archived completes the course" do
    enrollment = enroll(ANA, @course)
    first, second = @course.lessons.to_a
    create_lesson(@course.sections.first, position: 3).tap { complete(it) }
    study(second)

    results = while_uncommitted(-> { complete(first) }) { archive(second) }

    assert_equal [ true, :archived ], results
    assert_equal [ true, true ], enrollment.reload.then { [ it.completed?, it.completed_by_archiving? ] }
  end

  test "who finishes the course while a lesson is restored ends up with it pending" do
    enrollment = enroll(ANA, @course)
    first, second = @course.lessons.to_a
    study(second)
    restore = -> { Learning::Course.find(@course.id).restore_lesson(Learning::Lesson.find(second.id)) }

    @course.archive_lesson(second)
    assert_equal [ true, :restored ], while_uncommitted(-> { complete(first) }) { restore.() }
    assert_not_predicate enrollment.reload, :completed?

    Learning::LessonProgress.where(lesson: first).delete_all
    @course.archive_lesson(second.reload)
    assert_equal [ :restored, true ], while_uncommitted(restore) { complete(first) }
    assert_not_predicate enrollment.reload, :completed?
  end

  test "a lesson archived while someone saves the position or completes it records nothing" do
    enroll(ANA, @course)
    lesson = @course.first_lesson
    stale = Learning::Lesson.find(lesson.id)
    study(lesson)

    [ -> { study(stale, seconds: 12) }, -> { complete(stale) } ].each do |action|
      results = while_uncommitted(-> { @course.archive_lesson(lesson) }) do
        action.call
      rescue ActiveRecord::RecordNotFound
        :not_found
      end

      assert_equal [ :archived, :not_found ], results
      assert_equal [ [ 10, nil ] ], Learning::LessonProgress.pluck(:position_seconds, :completed_at)
      @course.restore_lesson(lesson)
    end
  end

  test "a lesson is archived after a completion that came first, without an error for anyone" do
    enrollment = enroll(ANA, @course)
    lesson = @course.first_lesson
    study(lesson)
    archiving = nil

    completed = ApplicationRecord.transaction do
      enrollment.lock!
      archiving = Thread.new { ApplicationRecord.connection_pool.with_connection { archive(lesson) } }
      wait_until_blocked
      complete(lesson)
    end

    assert_equal [ true, :archived ], [ completed, archiving.value ]
    assert_predicate Learning::LessonProgress.sole, :completed?
  end

  test "two people archiving the last two lessons leave one" do
    enroll(ANA, @course)
    first, second = @course.lessons.to_a
    [ first, second ].each { study(it) }

    assert_equal [ :archived, :last_lesson ], while_uncommitted(-> { @course.archive_lesson(first) }) { archive(second) }
    assert_equal [ second ], @course.lessons.to_a
  end

  test "two people adding at once keep both sections and both lessons, in an order that does not change" do
    add_section = ->(title) { Learning::Course.find(@course.id).add_section(title:) }
    while_uncommitted(-> { add_section.("Um") }) { add_section.("Dois") }
    assert_equal [ [ "Um", 2 ], [ "Dois", 3 ] ], @course.reload.sections.last(2).map { [ it.title, it.position ] }

    section = @course.sections.first
    add_lesson = ->(title) { Learning::Section.find(section.id).add_lesson(kind: "text", title:, body: "Texto") }
    while_uncommitted(-> { add_lesson.("Um") }) { add_lesson.("Dois") }
    assert_equal [ [ "Um", 3 ], [ "Dois", 4 ] ], section.reload.lessons.last(2).map { [ it.title, it.position ] }
  end

  test "the same lesson form sent twice at once creates one lesson" do
    section, token = @course.sections.first, SecureRandom.uuid
    add = ->(title) { Learning::Section.find(section.id).add_lesson(token:, kind: "text", title:, body: "Texto") }

    first, second = while_uncommitted(-> { add.("Um") }) { add.("Dois") }

    assert_equal first, second
    assert_equal [ "Dois" ], Learning::Lesson.where(submission_token: token).pluck(:title)
  end

  test "two admins removing the last two instructors at once leave one" do
    @admins << ADMIN
    course = create_course(instructors: [ INSTRUCTOR, OTHER_INSTRUCTOR ])

    results = while_uncommitted(-> { course.remove_instructor(INSTRUCTOR, by: ADMIN) }) do
      Learning::Course.find(course.id).remove_instructor(OTHER_INSTRUCTOR, by: ADMIN)
    end

    assert_equal [ :removed, :last_instructor ], results
    assert_equal [ OTHER_INSTRUCTOR ], Learning.instructor_ids(course.id)
  end

  test "two people moving lessons at once make both moves, without repeating a position" do
    course = create_course(sections: [ 3 ])
    section, (first, second, third) = course.sections.first, course.lessons.to_a

    results = while_uncommitted(-> { course.move_lesson(third, section_id: section.id, before: first.id) }) do
      Learning::Course.find(course.id).move_lesson(Learning::Lesson.find(first.id), section_id: section.id)
    end

    assert_equal [ :moved, :moved ], results
    assert_equal [ [ third, 1 ], [ second, 2 ], [ first, 3 ] ], course.lessons.map { [ it, it.position ] }
  end

  test "a lesson added while another one moves goes to the end" do
    section, first = @course.sections.first, @course.first_lesson

    _, added = while_uncommitted(-> { @course.move_lesson(first, section_id: section.id) }) do
      Learning::Section.find(section.id).add_lesson(kind: "text", title: "Nova", body: "Texto")
    end

    assert_equal added, @course.lessons.last
    assert_equal [ 1, 2, 3 ], @course.lessons.map(&:position)
  end

  test "two first positions at once keep one record" do
    lesson = @course.first_lesson
    enroll(ANA, @course)
    save = ->(seconds) { Learning::LessonProgress.record_position(user_id: ANA, lesson:, seconds:, from: 0, video_id: lesson.external_video_id) }

    results = while_uncommitted(-> { save.(10) }) { save.(12) }

    assert_equal [ :saved, :saved ], results
    assert_equal [ 12 ], Learning::LessonProgress.where(user_id: ANA).pluck(:position_seconds)
  end

  test "a first position and a completion at once keep one record with both" do
    lesson = @course.first_lesson
    enroll(ANA, @course)

    while_uncommitted(-> { Learning::LessonProgress.complete(user_id: ANA, lesson:) }) do
      Learning::LessonProgress.record_position(user_id: ANA, lesson:, seconds: 12, from: 0, video_id: lesson.external_video_id)
    end

    progress = Learning::LessonProgress.where(user_id: ANA).sole
    assert_equal 12, progress.position_seconds
    assert progress.completed?
  end

  test "completing the last two lessons at once completes the course" do
    enrollment = enroll(ANA, @course)
    first, second = @course.lessons.to_a

    while_uncommitted(-> { Learning::LessonProgress.complete(user_id: ANA, lesson: first) }) do
      Learning::LessonProgress.complete(user_id: ANA, lesson: Learning::Lesson.find(second.id))
    end

    assert enrollment.reload.completed?
  end

  private
    def study(lesson, seconds: 10) = Learning::LessonProgress.record_position(user_id: ANA, lesson:, seconds:, from: 0, video_id: lesson.external_video_id)

    def complete(lesson) = Learning::LessonProgress.complete(user_id: ANA, lesson:)

    # Como em outro pedido, que busca as linhas de novo.
    def archive(lesson) = Learning::Course.find(@course.id).archive_lesson(Learning::Lesson.find(lesson.id))

    # Roda o bloco enquanto first já gravou, mas ainda não confirmou. É o pior momento para ele.
    def while_uncommitted(first, &block)
      second = nil
      result = ApplicationRecord.transaction do
        first.call.tap do
          second = Thread.new { ApplicationRecord.connection_pool.with_connection(&block) }
          wait_until_blocked
        end
      end

      [ result, second.value ]
    end

    def wait_until_blocked
      100.times do
        waiting = ApplicationRecord.uncached do
          ApplicationRecord.connection.select_value("SELECT COUNT(*) FROM pg_locks WHERE NOT granted")
        end
        return if waiting.positive?
        sleep 0.02
      end
      flunk "The second request never waited for the first"
    end
end
