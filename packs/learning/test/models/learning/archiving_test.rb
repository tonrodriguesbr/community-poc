require "test_helper"
require_relative "../../course_factory"

# Tirar do curso uma aula que alguém já começou, e devolvê-la.
class Learning::ArchivingTest < ActiveSupport::TestCase
  include CourseFactory
  include AccountsTestHelper

  setup do
    @course = create_course(sections: [ 3, 1 ])
    @first, @second, @third, @fourth = @course.lessons.to_a
    @section, @last_section = @course.sections.to_a
    @enrollment = enroll(ANA, @course)
  end

  # Arquivar uma aula

  test "an archived lesson leaves the course and keeps what everyone did" do
    [ @first, @second ].each { complete(it) }
    study(@third, seconds: 90)
    before = everything_done

    assert_equal :archived, @course.archive_lesson(@second)
    assert_equal [ @first, @third, @fourth ], @course.lessons.to_a
    assert_equal [ 1, 3 ], progress
    assert_equal before, everything_done
  end

  test "the counts and the lists have only the active lessons, also with a whole section archived" do
    complete(@fourth)
    archive_section(@last_section)

    [ Learning::Course.catalog, Learning::Course.all.with_lessons_count ].each do |courses|
      assert_equal [ [ @course, 3 ] ], courses.map { [ it, it.lessons_count ] }
    end
    assert_equal [ @last_section ], @course.empty_sections
    assert_equal [ [], [ @fourth ], [ @fourth ] ],
      @last_section.reload.then { [ it.active_lessons, it.archived_lessons, it.lessons ].map(&:to_a) }
  end

  test "only a lesson with progress is archived, and archiving again changes nothing" do
    assert_equal :not_started, @course.archive_lesson(@first)
    assert_not_predicate @first.reload, :archived?

    study(@first)
    assert_equal :archived, @course.archive_lesson(@first)
    assert_no_changes(-> { @first.reload.attributes }) { travel(1.hour) { assert_equal :archived, @course.archive_lesson(@first) } }
  end

  test "an archived lesson is not removed alone, even without progress" do
    study(@first)
    archive_section(@section)

    [ @first, @second ].each { assert_equal :archived, @course.remove_lesson(it) }
    assert_equal 4, Learning::Lesson.count
  end

  test "the course is completed for who was only missing that lesson, and nobody else changes" do
    beto = enroll(BETO, @course)
    finished = enroll(3, @course).tap { it.update!(completed_at: Time.zone.local(2026, 1, 5)) }
    [ @first, @second, @third ].each { complete(it) }
    study(@fourth, user_id: BETO)

    @course.archive_lesson(@fourth)
    assert_equal [ true, true ], state(@enrollment)
    assert_equal [ false, false ], state(beto)
    assert_equal [ true, false ], state(finished)
    assert_equal Time.zone.local(2026, 1, 5), finished.completed_at
  end

  test "a published or archived course keeps one active lesson, and a draft may have none" do
    study(@fourth)
    archive_section(@section, start: @first)

    %w[ published archived ].each do |status|
      @course.update!(status:)
      assert @course.last_lessons?([ @fourth ])
      assert_equal :last_lesson, @course.archive_lesson(@fourth)
      assert_equal :last_lesson, archive_section(@last_section)
    end
    assert_equal [ @fourth ], @course.lessons.to_a

    @course.draft!
    assert_equal :archived, @course.archive_lesson(@fourth)
    assert_empty @course.lessons
    assert_not_predicate @enrollment.reload, :completed?
  end

  test "an archived course does not lose its last lesson by a removal either" do
    @course.archived!
    @course.remove_section(@section, confirmed: [ @first, @second, @third ].map(&:id))

    assert_equal :last_lesson, @course.remove_lesson(@fourth)
    assert_equal :last_lesson, @course.remove_section(@last_section, confirmed: [ @fourth.id ])
  end

  # Onde a pessoa parou

  test "who stopped in the archived lesson continues in the next pending one" do
    complete(@second)
    study(@first)

    @course.archive_lesson(@first)
    assert_equal @third, @enrollment.resume_lesson
    assert_equal @third.id, Learning.continue_watching(ANA).lesson_id

    study(@fourth)
    @course.archive_lesson(@fourth)
    assert_equal @third, @enrollment.resume_lesson
  end

  test "the last activity counts what was done in an archived lesson" do
    travel(1.day) { study(@first) }
    @course.archive_lesson(@first)

    assert_equal Learning::LessonProgress.sole.updated_at, @enrollment.last_activity_at
  end

  # Com a página do aluno aberta

  test "nothing is recorded in a lesson that was archived with the page open" do
    study(@first)
    open_page = Learning::Lesson.find(@first.id)
    @course.archive_lesson(@first)

    assert_no_changes(-> { everything_done }) do
      assert_raises(ActiveRecord::RecordNotFound) { complete(open_page) }
      assert_raises(ActiveRecord::RecordNotFound) { study(open_page, seconds: 20, from: 10) }
    end
  end

  test "the next lesson of one archived in the middle of the request is the pending one after it" do
    [ @first, @second ].each { complete(it) }
    @course.archive_lesson(@second)

    assert_equal @third, @enrollment.next_lesson_after(@second)
  end

  # Módulo

  test "archives the lessons of a section that were shown, and the section stays" do
    study(@second)

    assert_equal :archived, archive_section(@section)
    assert_equal [ @fourth ], @course.lessons.to_a
    assert_equal [ @section, @last_section ], @course.sections.reload.to_a
  end

  test "archives nothing when the active lessons are not the ones that were shown" do
    study(@first)
    @course.archive_lesson(@first)

    [ [], [ @second.id ], [ @first.id, @second.id, @third.id ] ].each do |confirmed|
      assert_equal :changed, @course.archive_section(@section, confirmed:)
    end
    assert_equal [ @second, @third, @fourth ], @course.lessons.to_a

    # Basta o progresso em uma arquivada: o módulo não pode ser apagado.
    assert_equal :archived, @course.archive_section(@section, confirmed: [ @third.id.to_s, @second.id.to_s ])
  end

  test "a section where nobody started anything is not archived" do
    assert_equal :not_started, archive_section(@section)
    assert_equal 4, @course.lessons.count
  end

  test "a section is removed with its archived lessons, unless one of them has progress" do
    study(@first)
    archive_section(@section)
    all = @section.lessons.ids

    assert_equal :started, @course.remove_section(@section, confirmed: all)
    Learning::LessonProgress.delete_all
    assert_equal :changed, @course.remove_section(@section, confirmed: [])
    assert_equal :removed, @course.remove_section(@section, confirmed: all)
    assert_equal [ @fourth ], Learning::Lesson.all.to_a
  end

  # Restaurar

  test "a restored lesson goes to the end of its section, with the progress of everyone" do
    complete(@first)
    enroll(BETO, @course)
    study(@first, user_id: BETO, seconds: 42)
    @course.archive_lesson(@first)
    before = everything_done

    @course.restore_lesson(@first)
    assert_equal [ @second, @third, @first, @fourth ], @course.lessons.to_a
    assert_equal before, everything_done
    assert_equal [ 1, 4 ], progress
    assert_no_changes(-> { @first.reload.attributes }) { @course.restore_lesson(@first) }
  end

  test "restoring reopens the course of who only finished it because the lesson left" do
    [ @first, @second, @third ].each { complete(it) }
    study(@fourth)
    @course.archive_lesson(@fourth)
    assert_nil Learning.continue_watching(ANA)

    @course.restore_lesson(@fourth)
    assert_equal [ false, false ], state(@enrollment)
    assert_equal :in_progress, @course.stage_for(ANA)
    assert_equal @fourth.id, Learning.continue_watching(ANA).lesson_id

    complete(@fourth)
    assert_equal [ true, false ], state(@enrollment)
  end

  test "restoring also reopens the course of who did the lessons that were left while it was out" do
    study(@fourth)
    @course.archive_lesson(@fourth)
    [ @first, @second, @third ].each { complete(it) }
    assert_equal [ true, false ], state(@enrollment)

    @course.restore_lesson(@fourth)
    assert_equal [ false, false ], state(@enrollment)
    assert_equal [ 3, 4 ], progress
    assert_equal @fourth, @enrollment.resume_lesson
  end

  test "who had finished the course before the lesson was archived stays completed, with the same date" do
    done = Time.zone.local(2026, 1, 5)
    travel_to(done) { [ @first, @second, @third, @fourth ].each { complete(it) } }
    @course.archive_lesson(@fourth)
    @course.restore_lesson(@fourth)

    assert_equal [ true, false ], state(@enrollment)
    assert_equal done, @enrollment.completed_at
  end

  test "one of the two missing lessons is enough to reopen, and one that was done is not" do
    [ @second, @third ].each { complete(it) }
    enroll(BETO, @course)
    study(@first, user_id: BETO)
    @course.archive_lesson(@second)
    @course.archive_lesson(@first)
    study(@fourth, user_id: BETO)
    create_lesson(create_section(@course, position: 3))
    @course.archive_section(@last_section, confirmed: [ @fourth.id ])
    assert_equal [ false, false ], state(@enrollment)

    complete(@course.lessons.last)
    assert_equal [ true, false ], state(@enrollment)

    @course.restore_lesson(@second)
    assert_equal [ true, false ], state(@enrollment)
    @course.restore_lesson(@first)
    assert_equal [ false, false ], state(@enrollment)
  end

  test "a new lesson reopens nobody" do
    [ @first, @second, @third ].each { complete(it) }
    study(@fourth)
    @course.archive_lesson(@fourth)
    @section.add_lesson(kind: "text", title: "Nova", body: "Texto")

    assert_equal [ true, true ], state(@enrollment)
  end

  test "a new lesson archived and restored reopens nobody, and the one that was missing still does" do
    [ @first, @second, @third ].each { complete(it) }
    study(@fourth)
    @course.archive_lesson(@fourth)
    added = @section.add_lesson(kind: "text", title: "Nova", body: "Texto")
    enroll(BETO, @course)
    complete(added, user_id: BETO)

    assert_equal :archived, @course.archive_lesson(added)
    @course.restore_lesson(added)
    assert_equal [ true, true ], state(@enrollment)

    @course.restore_lesson(@fourth)
    assert_equal [ false, false ], state(@enrollment)
  end

  test "a removal that completes the course because another lesson is archived is undone with it" do
    [ @first, @second ].each { complete(it) }
    study(@third)
    @course.archive_lesson(@third)
    create_lesson(@section, position: 9).tap { complete(it) }
    @course.remove_lesson(@fourth)
    assert_equal [ true, true ], state(@enrollment)

    @course.restore_lesson(@third)
    assert_equal [ false, false ], state(@enrollment)
  end

  private
    def complete(lesson, user_id: ANA) = assert(Learning::LessonProgress.complete(user_id:, lesson:))

    def study(lesson, user_id: ANA, seconds: 10, from: 0)
      Learning::LessonProgress.record_position(user_id:, lesson:, seconds:, from:, video_id: lesson.external_video_id)
    end

    def archive_section(section, start: nil)
      study(start) if start
      @course.archive_section(section, confirmed: section.reload.active_lessons.ids)
    end

    def progress = @enrollment.progress.then { [ it.completed, it.total ] }

    def state(enrollment) = enrollment.reload.then { [ it.completed?, it.completed_by_archiving? ] }

    def everything_done = Learning::LessonProgress.order(:id).map(&:attributes)
end
