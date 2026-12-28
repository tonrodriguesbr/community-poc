require "test_helper"
require_relative "../../course_factory"

# Montar um curso: módulos e aulas.
class Learning::BuildingTest < ActiveSupport::TestCase
  include CourseFactory
  include AccountsTestHelper

  setup { @course = create_course(sections: [ 1, 1 ], status: "draft") }

  # Módulos

  test "a new section goes to the end of the course" do
    section = @course.add_section(title: "  Na prática ")

    assert_equal section, @course.reload.sections.last
    assert_equal [ "Na prática", 3 ], [ section.title, section.position ]
    assert_equal 1, create_course(title: "Vazio", sections: []).add_section(title: "Primeiro").position
  end

  test "a section needs a title of up to 120 letters" do
    assert_predicate @course.add_section(title: "é" * 120), :persisted?

    { nil => "O título não pode ficar em branco", "  " => "O título não pode ficar em branco",
      "a" * 121 => "O título precisa ter no máximo 120 caracteres" }.each do |title, message|
      section = @course.add_section(title:)
      assert_not_predicate section, :persisted?
      assert_equal [ message ], section.errors.full_messages
    end
    assert_equal 121, @course.add_section(title: "a" * 121).title.size
  end

  test "only who manages the course reaches its sections" do
    @admins << ADMIN
    other = create_course(instructors: [ OTHER_INSTRUCTOR ])
    enroll(ANA, other)

    assert_equal @course.sections, Learning::Section.manageable_by(INSTRUCTOR).order(:id)
    assert_equal other.sections, Learning::Section.manageable_by(OTHER_INSTRUCTOR)
    assert_equal 3, Learning::Section.manageable_by(ADMIN).count
    [ ANA, nil ].each { assert_empty Learning::Section.manageable_by(it) }
  end

  # Aulas

  test "a new text lesson goes to the end of its section" do
    section = @course.sections.first
    lesson = add_text(section, title: " Leitura ", body: "\n    código\r\nfim \n")

    assert_equal [ "Leitura", "    código\nfim", 2, "text" ], lesson.reload.then { [ it.title, it.body, it.position, it.kind ] }
    assert_equal lesson, section.reload.lessons.last
    assert_equal lesson, @course.lessons.second
  end

  test "a lesson needs a title, a kind and a text, and keeps what was written" do
    section = @course.sections.first

    { { title: " " } => "O título não pode ficar em branco", { title: "a" * 121 } => "O título precisa ter no máximo 120 caracteres",
      { body: " \n " } => "O texto não pode ficar em branco", { body: nil } => "O texto não pode ficar em branco",
      { body: "a" * 20_001 } => "O texto precisa ter no máximo 20000 caracteres" }.each do |attributes, message|
      lesson = add_text(section, **attributes)
      assert_not_predicate lesson, :persisted?
      assert_equal [ message ], lesson.errors.full_messages
    end

    [ nil, "", "quiz" ].each do |kind|
      lesson = add_text(section, kind:, body: "Escrito")
      assert_equal [ "Escolha o tipo da aula" ], lesson.errors[:kind], kind.inspect
      assert_equal "Escrito", lesson.body
    end
    assert_equal 1, section.lessons.count
  end

  test "the text goes up to 20,000 letters, with a line break as one" do
    assert_predicate add_text(@course.sections.first, body: "#{"a" * 19_998}\r\nb"), :persisted?
    assert_equal 20_001, add_text(@course.sections.first, body: "a" * 20_001).body.size
  end

  test "shows the text as Markdown, and what is not in the closed set as text" do
    assert_equal "<p>use <code>a</code></p>", add_text(@course.sections.first, body: "use `a`").html
    assert_equal "<p>&lt;script&gt;alert(1)&lt;/script&gt;</p>", add_text(@course.sections.first, body: "<script>alert(1)</script>").html
    assert_equal "<p>aqui</p>", add_text(@course.sections.first, body: "[aqui](javascript:alert(1))").html
  end

  test "a video lesson keeps only the id, and gives the link back" do
    lesson = add_video(@course.sections.first, link: " https://youtu.be/_G9wgHlFSQA?t=30 ", external_video_author: " Canal ")

    assert_equal [ "video", "_G9wgHlFSQA", "Canal", nil ],
      lesson.reload.then { [ it.kind, it.external_video_id, it.external_video_author, it.body ] }
    assert_equal "https://www.youtube.com/watch?v=_G9wgHlFSQA", Learning::Lesson.find(lesson.id).link
  end

  test "a video lesson needs a link to a video and the name of the channel, and keeps what was written" do
    { { link: " " } => "Cole o link do vídeo", { link: nil } => "Cole o link do vídeo",
      { link: "https://vimeo.com/1" } => "Link não reconhecido" }.each do |attributes, message|
      lesson = add_video(@course.sections.first, **attributes)
      assert_not_predicate lesson, :persisted?
      assert_equal({ external_video_id: [ message ] }, lesson.errors.to_hash)
      assert_equal attributes[:link].to_s, lesson.link
    end

    { " " => "O nome do canal não pode ficar em branco", nil => "O nome do canal não pode ficar em branco",
      "a" * 121 => "O nome do canal precisa ter no máximo 120 caracteres" }.each do |external_video_author, message|
      lesson = add_video(@course.sections.first, external_video_author:)
      assert_not_predicate lesson, :persisted?
      assert_equal [ message ], lesson.errors.full_messages
      assert_equal "https://youtu.be/_G9wgHlFSQA", lesson.link
    end
    assert_predicate add_video(@course.sections.first, external_video_author: "a" * 120), :persisted?
  end

  test "keeps only the content of the chosen kind" do
    text = add_text(@course.sections.first, link: "https://vimeo.com/1", external_video_author: "a" * 121)
    video = add_video(@course.sections.first, body: "a" * 20_001)

    assert_equal [ nil, nil, "Texto" ], text.reload.then { [ it.external_video_id, it.external_video_author, it.body ] }
    assert_nil video.reload.body
  end

  test "a lesson added to a published course is pending for who is doing it, and does not undo a completion" do
    @course.published!
    doing, finished = enroll(ANA, @course), enroll(BETO, @course)
    @course.lessons.each { Learning::LessonProgress.complete(user_id: BETO, lesson: it) }
    lesson = add_text(@course.sections.last)

    assert_includes doing.pending_lessons, lesson
    assert_includes finished.reload.pending_lessons, lesson
    assert_predicate finished, :completed?
  end

  # Reenvio

  test "the same form sent again keeps one section and one lesson, with what was sent last" do
    token, section = SecureRandom.uuid, @course.sections.first
    first = @course.add_section(token:, title: "Um")
    assert_equal first, @course.add_section(token:, title: "Dois")
    assert_equal [ [ "Dois", 3 ] ], Learning::Section.where(submission_token: token).pluck(:title, :position)

    first = add_text(section, token:, title: "Um")
    assert_equal first, add_text(section, token:, title: "Dois", body: "Outro")
    assert_equal [ [ "Dois", "Outro", 2 ] ], Learning::Lesson.where(submission_token: token).pluck(:title, :body, :position)
  end

  test "another form with the same title is another lesson" do
    section = @course.sections.first

    assert_difference(-> { section.lessons.count }, 2) { 2.times { add_text(section, token: SecureRandom.uuid, title: "Igual") } }
  end

  test "the code of a form of another course finds nothing" do
    token = SecureRandom.uuid
    other = create_course(instructors: [ OTHER_INSTRUCTOR ])
    other.add_section(token:, title: "Dele")
    add_text(other.sections.first, token:, title: "Dela")

    assert_raises(ActiveRecord::RecordNotFound) { @course.add_section(token:, title: "Meu") }
    assert_raises(ActiveRecord::RecordNotFound) { add_text(@course.sections.first, token:, title: "Minha") }
    assert_equal [ "Dele", "Dela" ], [ Learning::Section, Learning::Lesson ].map { it.find_by!(submission_token: token).title }
  end

  test "a section that was removed takes no lessons" do
    section = @course.sections.last
    Learning::Section.find(section.id).destroy

    assert_raises(ActiveRecord::RecordNotFound) { add_text(section) }
  end

  private
    def add_text(section, title: "Leitura", body: "Texto", kind: "text", token: nil, **)
      section.add_lesson(token:, kind:, title:, body:, **)
    end

    def add_video(section, link: "https://youtu.be/_G9wgHlFSQA", external_video_author: "Canal", **)
      section.add_lesson(kind: "video", title: "Vídeo", link:, external_video_author:, **)
    end
end
