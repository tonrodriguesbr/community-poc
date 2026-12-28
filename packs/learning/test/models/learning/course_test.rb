require "test_helper"
require_relative "../../course_factory"

class Learning::CourseTest < ActiveSupport::TestCase
  include CourseFactory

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

  test "an instructor opens the first lesson without becoming a student" do
    [ "published", "draft", "archived" ].each do |status|
      course = create_course(status:)

      assert_equal course.first_lesson, course.start(INSTRUCTOR)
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
    def assert_visible(course, user_id)
      assert_includes Learning::Course.visible_to(user_id), course, user_id.inspect
    end

    def assert_not_visible(course, user_id)
      assert_not_includes Learning::Course.visible_to(user_id), course, user_id.inspect
    end
end
