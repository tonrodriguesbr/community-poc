require "test_helper"
require_relative "../../course_factory"

# Corrigir e remover o que já foi criado.
class Learning::CorrectingTest < ActiveSupport::TestCase
  include CourseFactory
  include AccountsTestHelper

  OTHER_VIDEO = "https://youtu.be/_G9wgHlFSQA"

  setup do
    @course = create_course(sections: [ 2, 1 ])
    @first, @second, @third = @course.lessons.to_a
  end

  # Editar

  test "renames a section, with the same limits of a new one" do
    section = @course.sections.first

    assert section.rename("  Outro ")
    assert_equal "Outro", section.reload.title
    [ nil, " ", "a" * 121 ].each { assert_not fresh(section).rename(it) }
    assert_equal "Outro", section.reload.title
  end

  test "corrects a video lesson, without a text" do
    assert @first.revise(title: " Novo ", link: OTHER_VIDEO, external_video_author: "Outro canal", body: "Texto")

    assert_equal [ "Novo", "_G9wgHlFSQA", "Outro canal", nil, "video" ],
      @first.reload.then { [ it.title, it.external_video_id, it.external_video_author, it.body, it.kind ] }
  end

  test "corrects a text lesson, without a video" do
    lesson = create_lesson(@course.sections.first, kind: "text", body: "Texto", external_video_id: nil, external_video_author: nil)

    assert lesson.revise(title: "Novo", body: "Outro", link: "https://vimeo.com/1", external_video_author: "Canal")
    assert_equal [ "Novo", "Outro", nil, nil ],
      lesson.reload.then { [ it.title, it.body, it.external_video_id, it.external_video_author ] }

    [ { title: " ", body: "Outro" }, { title: "Novo", body: " " }, { title: "Novo", body: "a" * 20_001 } ].each do |invalid|
      assert_not fresh(lesson).revise(**invalid)
    end
  end

  test "a video lesson keeps the limits of a new one" do
    [ { link: "https://vimeo.com/1" }, { link: "" }, { external_video_author: " " }, { title: "a" * 121 } ].each do |invalid|
      assert_not fresh(@first).revise(title: "Novo", link: OTHER_VIDEO, external_video_author: "Canal", **invalid)
    end
    assert_equal "Aula", @first.reload.title
  end

  test "the last one to send wins" do
    mine, theirs = Learning::Lesson.find(@first.id), Learning::Lesson.find(@first.id)

    assert mine.revise(title: "Meu", link: mine.link, external_video_author: "Canal")
    assert theirs.revise(title: "Deles", link: OTHER_VIDEO, external_video_author: "Canal")
    assert_equal [ "Deles", "_G9wgHlFSQA" ], @first.reload.then { [ it.title, it.external_video_id ] }
  end

  # Trocar o vídeo de uma aula que alguém já começou

  test "without a confirmation of that very video, nothing changes" do
    study(@first)

    [ nil, "", "dQw4w9WgXcQ", "abcdefghijk" ].each do |confirmed_video_id|
      lesson = fresh(@first)

      assert_not swap(lesson, confirmed_video_id:), confirmed_video_id.inspect
      assert_predicate lesson, :swap_unconfirmed?
      assert_equal OTHER_VIDEO, lesson.link
    end
    assert_equal [ "Aula", "dQw4w9WgXcQ" ], @first.reload.then { [ it.title, it.external_video_id ] }
    assert_equal 10, position_of(ANA, @first)
  end

  test "with the confirmation, everyone goes back to the start, and what was completed stays" do
    ana, beto = study(@first), study(@first, user_id: BETO)
    [ @first, @second, @third ].each { Learning::LessonProgress.complete(user_id: BETO, lesson: it) }
    study(@second)
    before = [ ana, beto ].map { it.reload.attributes }
    dates = -> { Learning::LessonProgress.order(:id).pluck(:completed_at, :updated_at) }

    assert_no_changes(dates) { assert swap(@first, confirmed_video_id: "_G9wgHlFSQA") }
    assert_equal "_G9wgHlFSQA", @first.reload.external_video_id
    assert_equal [ 0, 0, 10 ], [ position_of(ANA, @first), position_of(BETO, @first), position_of(ANA, @second) ]
    assert_equal before, [ ana, beto ].map { it.reload.attributes }
  end

  test "the lesson to continue is the same after the swap, from its start" do
    study(@second)
    travel 1.minute
    study(@first)

    assert_no_changes(-> { Learning.continue_watching(ANA).lesson_id }) { swap(@first, confirmed_video_id: "_G9wgHlFSQA") }
    assert_nil Learning.continue_watching(ANA).position_seconds
  end

  test "changing only the title or the channel, or a lesson nobody started, asks for nothing" do
    study(@first)

    assert @first.revise(title: "Novo", link: "youtu.be/dQw4w9WgXcQ?t=9", external_video_author: "Outro canal")
    assert_equal [ "Novo", "dQw4w9WgXcQ", "Outro canal" ],
      @first.reload.then { [ it.title, it.external_video_id, it.external_video_author ] }
    assert_equal 10, position_of(ANA, @first)
    assert swap(@second)
  end

  test "a link that is not recognized is only that, with nothing to confirm" do
    study(@first)

    assert_not @first.revise(title: "Novo", link: "https://vimeo.com/1", external_video_author: "Canal", confirmed_video_id: "")
    assert_equal [ "Link não reconhecido" ], @first.errors[:external_video_id]
    assert_not @first.swap_unconfirmed?
  end

  test "the kind does not change, with progress or without it" do
    [ @first, @second ].each do |lesson|
      study(lesson) if lesson == @first
      lesson.revise(title: "Novo", body: "Texto", link: lesson.link, external_video_author: "Canal")
      assert_equal [ "video", nil ], lesson.reload.then { [ it.kind, it.body ] }
    end
  end

  test "sending the form of a new lesson again does not change what someone started" do
    token, section = SecureRandom.uuid, @course.sections.first
    lesson = section.add_lesson(token:, kind: "video", title: "Vídeo", link: OTHER_VIDEO, external_video_author: "Canal")
    study(lesson)

    assert_predicate section.add_lesson(token:, kind: "text", title: "Texto", body: "Texto").errors[:kind], :any?
    other = section.add_lesson(token:, kind: "video", title: "Outro", link: "youtu.be/dQw4w9WgXcQ", external_video_author: "Canal")
    assert_equal [ "Algum aluno já começou esta aula com outro vídeo" ], other.errors[:external_video_id]
    assert_equal [ "video", "Vídeo", "_G9wgHlFSQA" ], lesson.reload.then { [ it.kind, it.title, it.external_video_id ] }
  end

  test "who removed it first wins over who edits" do
    section, lesson = @course.sections.last, Learning::Lesson.find(@third.id)
    stale = Learning::Section.find(section.id)
    @course.remove_section(section, confirmed: [ @third.id ])

    assert_raises(ActiveRecord::RecordNotFound) { stale.rename("Outro") }
    assert_raises(ActiveRecord::RecordNotFound) { lesson.revise(title: "Outro", link: OTHER_VIDEO, external_video_author: "Canal") }
    assert_raises(ActiveRecord::RecordNotFound) { @course.remove_lesson(lesson) }
  end

  test "only who manages the course reaches its lessons" do
    @admins << ADMIN
    enroll(ANA, @course)

    [ INSTRUCTOR, ADMIN ].each { assert_equal 3, Learning::Lesson.manageable_by(it).count }
    [ OTHER_INSTRUCTOR, ANA, nil ].each { assert_empty Learning::Lesson.manageable_by(it) }
  end

  # Remover

  test "removes a lesson and keeps the order of the others" do
    assert_equal :removed, @course.remove_lesson(@first)
    assert_equal [ @second, @third ], @course.lessons.to_a
  end

  test "removes a section with the lessons that were shown" do
    section = @course.sections.first

    assert_equal :removed, @course.remove_section(section, confirmed: [ @second.id.to_s, @first.id.to_s ])
    assert_equal [ @third ], @course.lessons.to_a
    assert_not Learning::Section.exists?(section.id)
  end

  test "removes nothing when the lessons are not the ones that were shown" do
    section = @course.sections.first
    added = create_lesson(section, position: 3)

    [ [], [ @first.id ], [ @first.id, @second.id ], [ @first.id, @second.id, @third.id ] ].each do |confirmed|
      assert_equal :changed, @course.remove_section(section, confirmed:)
    end
    assert_equal [ @first, @second, added, @third ], @course.lessons.to_a

    added.destroy!
    assert_equal :changed, @course.remove_section(section, confirmed: [ @first.id, @second.id, added.id ])
  end

  test "a published course keeps at least one lesson, and a draft may have none" do
    @course.remove_section(@course.sections.first, confirmed: [ @first.id, @second.id ])
    empty = create_section(@course, position: 3)

    assert_equal :last_lesson, @course.remove_lesson(@third)
    assert_equal :last_lesson, @course.remove_section(@third.section, confirmed: [ @third.id ])
    assert_equal :removed, @course.remove_section(empty, confirmed: [])
    assert_equal [ @third ], @course.lessons.to_a

    @course.draft!
    assert_equal :removed, @course.remove_lesson(@third)
    assert_empty @course.lessons
  end

  test "a lesson someone started stays, and so does its section, in any state of the course" do
    study(@first)

    %w[ published draft archived ].each do |status|
      @course.update!(status:)
      assert_equal :started, @course.remove_lesson(@first)
      assert_equal :started, @course.remove_section(@first.section, confirmed: [ @first.id, @second.id ])
    end
    assert_equal :removed, @course.remove_lesson(@second)
    assert_equal [ @first, @third ], @course.lessons.to_a
  end

  test "removing the only pending lesson completes the course, and nobody else's" do
    ana, beto = enroll(ANA, @course), enroll(BETO, @course)
    finished = enroll(3, @course).tap { it.update!(completed_at: Time.zone.local(2026, 1, 5)) }
    [ @first, @second ].each { complete(ANA, it) }
    complete(BETO, @first)

    assert_equal :removed, @course.remove_lesson(@third)
    assert_predicate ana.reload, :completed?
    assert_not_predicate beto.reload, :completed?
    assert_equal [ 1, 2 ], beto.progress.then { [ it.completed, it.total ] }
    assert_equal Time.zone.local(2026, 1, 5), finished.reload.completed_at
  end

  test "removing a section with the only pending lessons completes the course" do
    ana = enroll(ANA, @course)
    complete(ANA, @third)

    @course.remove_section(@course.sections.first, confirmed: [ @first.id, @second.id ])
    assert_predicate ana.reload, :completed?
  end

  test "a page open on a lesson whose section was removed records nothing" do
    enroll(ANA, @course)
    lesson = Learning::Lesson.find(@third.id)
    @course.remove_section(@third.section, confirmed: [ @third.id ])

    assert_raises(ActiveRecord::RecordNotFound) { complete(ANA, lesson) }
    assert_raises(ActiveRecord::RecordNotFound) { study(lesson) }
  end

  private
    # Cada envio busca a linha de novo.
    def fresh(record) = record.class.find(record.id)

    def complete(user_id, lesson) = Learning::LessonProgress.complete(user_id:, lesson:)

    # Assiste até o segundo 10. Devolve a matrícula.
    def study(lesson, user_id: ANA)
      enrollment = lesson.enrollment_of(user_id) || enroll(user_id, @course)
      Learning::LessonProgress.record_position(user_id:, lesson:, seconds: 10, from: 0, video_id: lesson.external_video_id)
      enrollment
    end

    def swap(lesson, **) = lesson.revise(title: "Novo", link: OTHER_VIDEO, external_video_author: "Canal", **)

    def position_of(user_id, lesson) = Learning::LessonProgress.position_of(user_id:, lesson:)
end
