require "test_helper"
require_relative "../../course_factory"

class Learning::CourseTest < ActiveSupport::TestCase
  include CourseFactory
  include AccountsTestHelper

  # Catálogo e quem vê cada curso

  test "the catalog has only published courses" do
    create_course(title: "Rascunho", status: "draft")
    create_course(title: "Arquivado", status: "archived")
    create_course(title: "Publicado")

    assert_equal [ "Publicado" ], Learning::Course.catalog.map(&:title)
  end

  test "the catalog is in alphabetical order, whatever the case and the accents" do
    %w[ Rails árvores Zeitwerk Banco ].each { |title| create_course(title:) }

    assert_equal %w[ árvores Banco Rails Zeitwerk ], Learning::Course.catalog.map(&:title)
  end

  test "the catalog counts the lessons of every section" do
    create_course(title: "A", sections: [ 2, 0, 3 ])
    create_course(title: "B", sections: [])

    assert_equal [ 5, 0 ], Learning::Course.catalog.map(&:lessons_count)
  end

  test "everyone sees a published course" do
    course = create_course

    [ nil, ANA, INSTRUCTOR ].each { |user_id| assert_visible course, user_id }
  end

  test "only its own instructors see a draft" do
    course = create_course(status: "draft")
    create_course(status: "draft", instructors: [ OTHER_INSTRUCTOR ])
    enroll(BETO, course)

    assert_visible course, INSTRUCTOR
    [ nil, ANA, BETO, OTHER_INSTRUCTOR ].each { |user_id| assert_not_visible course, user_id }
  end

  test "only enrolled people and its instructors see an archived course" do
    course = create_course(status: "archived")
    enroll(ANA, course)

    [ ANA, INSTRUCTOR ].each { |user_id| assert_visible course, user_id }
    [ nil, BETO, OTHER_INSTRUCTOR ].each { |user_id| assert_not_visible course, user_id }
  end

  test "an admin sees every course" do
    @admins << ADMIN

    %w[ draft published archived ].each { assert_visible create_course(status: it), ADMIN }
  end

  # Gestão

  test "an admin manages every course, and an instructor only the ones they teach" do
    @admins << ADMIN
    mine, other = create_course, create_course(instructors: [ OTHER_INSTRUCTOR ], status: "draft")
    enroll(ANA, mine)

    assert_equal [ mine, other ], Learning::Course.manageable_by(ADMIN).order(:id)
    assert_equal [ mine ], Learning::Course.manageable_by(INSTRUCTOR)
    [ ANA, nil ].each { assert_empty Learning::Course.manageable_by(it), it.inspect }
  end

  test "the management list has drafts first, then published and archived, each in alphabetical order" do
    { "Zebra" => "draft", "água" => "archived", "Banco" => "published", "Árvore" => "published", "azul" => "draft" }
      .each { |title, status| create_course(title:, status:, sections: [ 1, 2 ]) }

    listed = Learning::Course.all.with_lessons_count.in_management_order
    assert_equal %w[ azul Zebra Árvore Banco água ], listed.map(&:title)
    assert_equal [ 3 ], listed.map(&:lessons_count).uniq
  end

  # Criar

  test "an admin creates a draft and chooses who teaches it" do
    course = create_by(ADMIN, title: "  Filas ", description: "a\r\nb", topic: "jobs", instructor_ids: [ "11", "10" ])

    assert_predicate course, :persisted?
    assert_equal [ "Filas", "a\nb", "jobs", "draft" ], course.reload.then { [ it.title, it.description, it.topic, it.status ] }
    assert_equal [ OTHER_INSTRUCTOR, INSTRUCTOR ], course.instructor_ids
    assert_equal [ course ], Learning::Course.manageable_by(INSTRUCTOR)
    assert_empty Learning::Course.catalog
    assert_not_visible course, ANA
  end

  test "nobody else creates a course, not even who teaches one" do
    create_course
    @accounts << INSTRUCTOR

    [ INSTRUCTOR, ANA, nil ].each do |user_id|
      assert_no_difference(-> { Learning::Course.count }) do
        assert_raises(ActiveRecord::RecordNotFound) { Learning::Course.create_by(user_id, title: "A", description: "", topic: "", instructor_ids: [ "10" ]) }
      end
    end
  end

  test "an admin can choose themselves, and the same person twice is one" do
    course = create_by(ADMIN, instructor_ids: [ "20", "20" ])

    assert_equal [ ADMIN ], course.reload.instructor_ids
  end

  test "without a title or an instructor nothing is stored, and what was filled in stays" do
    course = create_by(ADMIN, title: " ", description: "Descrição", instructor_ids: [ "10" ])
    assert_not_predicate course, :persisted?
    assert_equal [ "O título não pode ficar em branco" ], course.errors.full_messages
    assert_equal [ "Descrição", [ INSTRUCTOR ] ], [ course.description, course.instructor_ids ]

    assert_equal [ "Escolha pelo menos um instrutor" ], create_by(ADMIN, instructor_ids: []).errors[:course_instructors]
    assert_equal 0, Learning::Course.count
  end

  test "an instructor without an account is refused, and the ones with an account stay chosen" do
    [ "99", "10x", "", "-1", "9" * 30 ].each do |id|
      course = create_by(ADMIN, instructor_ids: [ "10", id ])

      assert_equal [ "Um dos instrutores não tem conta" ], course.errors[:course_instructors], id
      assert_equal [ INSTRUCTOR ], course.instructor_ids
    end
    assert_equal 0, Learning::Course.count
  end

  test "the title goes up to 120 letters and the description to 1,000, without cutting the text" do
    assert_predicate create_by(ADMIN, title: "é" * 120, description: "a" * 1_000), :persisted?

    course = create_by(ADMIN, title: "é" * 121, description: "a" * 1_001)
    assert_equal [ "O título precisa ter no máximo 120 caracteres", "A descrição precisa ter no máximo 1000 caracteres" ], course.errors.full_messages
    assert_equal [ 121, 1_001 ], [ course.title.size, course.description.size ]
  end

  test "a new course may have no topic, but not one outside the list" do
    assert_nil create_by(ADMIN, topic: "").reload.topic
    assert_equal [ "O assunto não está na lista" ], create_by(ADMIN, topic: "cobol").errors.full_messages
  end

  test "the same form sent again keeps one course, with what was sent last" do
    token = SecureRandom.uuid
    first = create_by(ADMIN, token:, title: "Filas", instructor_ids: [ "10" ])
    again = create_by(ADMIN, token:, title: "Filas e jobs", instructor_ids: [ "11", "20" ])

    assert_equal first, again
    assert_equal [ "Filas e jobs", [ OTHER_INSTRUCTOR, ADMIN ] ], Learning::Course.sole.then { [ it.title, it.instructor_ids ] }

    assert_predicate create_by(ADMIN, token:, title: "").errors, :any?
    assert_equal "Filas e jobs", Learning::Course.sole.title
  end

  test "another form with the same title is another course, and a broken code does not stop it" do
    [ SecureRandom.uuid, SecureRandom.uuid, nil, "abc", [ "a" ] ].each { create_by(ADMIN, token: it, title: "Filas") }

    assert_equal 5, Learning::Course.where(title: "Filas").count
  end

  # Conteúdo

  test "lessons follow the position of the section and then their own" do
    course = create_course(sections: [])
    last = create_section(course, position: 2)
    first = create_section(course, position: 1)
    lessons = [ [ last, 1 ], [ first, 2 ], [ first, 1 ] ].map { |section, position| create_lesson(section, position:) }

    assert_equal lessons.reverse, course.lessons.to_a
  end

  test "lessons with the same position follow the order of creation" do
    course = create_course(sections: [])
    section = create_section(course)
    lessons = 3.times.map { create_lesson(section, position: 1) }

    assert_equal lessons, course.lessons.to_a
    assert_equal lessons, section.lessons.to_a
  end

  test "the first lesson skips a section without lessons" do
    course = create_course(sections: [ 0, 1 ])

    assert_equal course.sections.last.lessons.sole, course.first_lesson
  end

  test "requires a title and at least one instructor" do
    assert build_course.valid?
    assert_not build_course(title: " ").valid?
    assert_not build_course(instructors: []).valid?
    assert_not build_course(status: "outro").valid?
  end

  test "the topic is one of the list, or none" do
    assert build_course(topic: "rails").valid?
    assert build_course(topic: nil).valid?
    [ "cobol", "Rails", "" ].each { assert_not build_course(topic: it).valid?, it.inspect }
  end

  test "the database refuses the same instructor twice" do
    course = create_course

    assert_raises(ActiveRecord::RecordNotUnique) { course.course_instructors.create!(user_id: INSTRUCTOR) }
  end

  # Começar o curso

  test "the stage tells who can start, continue, review or just look" do
    course = create_course
    enroll(ANA, course)
    enroll(BETO, course).update!(completed_at: Time.current)

    assert_equal :available, course.stage_for(nil)
    assert_equal :available, course.stage_for(OTHER_INSTRUCTOR)
    assert_equal :in_progress, course.stage_for(ANA)
    assert_equal :completed, course.stage_for(BETO)
    assert_equal :teaching, course.stage_for(INSTRUCTOR)

    enroll(INSTRUCTOR, course)
    assert_equal :in_progress, course.stage_for(INSTRUCTOR)

    @admins << ADMIN
    assert_equal :teaching, course.stage_for(ADMIN)
    enroll(ADMIN, course)
    assert_equal :in_progress, course.stage_for(ADMIN)
  end

  test "starting a published course enrolls the person and opens the first lesson" do
    course = create_course(sections: [ 0, 2 ])

    assert_equal course.first_lesson, course.start(ANA)
    assert_equal [ ANA ], course.enrollments.pluck(:user_id)
  end

  test "starting again keeps one enrollment and opens a lesson" do
    course = create_course

    2.times { assert_equal course.first_lesson, course.start(ANA) }
    assert_equal 1, course.enrollments.count
  end

  test "an instructor and an admin open the first lesson without becoming students" do
    @admins << ADMIN

    [ "published", "draft", "archived" ].each do |status|
      course = create_course(status:)

      [ INSTRUCTOR, ADMIN ].each { assert_equal course.first_lesson, course.start(it) }
      assert_empty course.enrollments
    end
  end

  test "a draft, an archived course and one without lessons take no new students" do
    [ create_course(status: "draft"), create_course(status: "archived"), create_course(sections: [ 0 ]) ].each do |course|
      course.start(ANA)
      assert_empty course.enrollments
    end
  end

  private
    def create_by(user_id, title: "Filas", description: "", topic: "", instructor_ids: [ "10" ], token: nil)
      @admins << ADMIN
      @accounts.concat [ INSTRUCTOR, OTHER_INSTRUCTOR, ADMIN ] - @accounts
      Learning::Course.create_by(user_id, title:, description:, topic:, instructor_ids:, token:)
    end

    def assert_visible(course, user_id)
      assert_includes Learning::Course.visible_to(user_id), course, user_id.inspect
    end

    def assert_not_visible(course, user_id)
      assert_not_includes Learning::Course.visible_to(user_id), course, user_id.inspect
    end
end
