require "test_helper"
require_relative "../../course_factory"

class Learning::ShowcaseTest < ActiveSupport::TestCase
  include CourseFactory
  include AccountsTestHelper
  include PreferencesTestHelper

  setup do
    @accounts << INSTRUCTOR << OTHER_INSTRUCTOR
    @postgres = create_course(title: "PostgreSQL", topic: "postgresql", sections: [ 1, 3 ])
    @rails = create_course(title: "Rails", topic: "rails")
    @testing = create_course(title: "Testes", topic: "testing")
  end

  test "highlights the course in progress with the latest activity, and where the person stopped" do
    travel_to(3.days.ago) { enroll(ANA, @rails) }
    travel_to(2.days.ago) { enroll(ANA, @testing) }
    assert_equal [ "Testes", %w[ PostgreSQL Rails ] ], shown_to(ANA)

    travel_to(1.day.ago) { complete(@rails.first_lesson) }
    assert_equal [ "Rails", %w[ PostgreSQL Testes ] ], shown_to(ANA)
    assert_equal [ @rails.lessons.last.id, [ true, false ] ], Learning::Showcase.new(ANA).continue.then { [ it.lesson_id, it.completed ] }
  end

  test "without a course in progress, highlights the first one suggested, with nothing to continue" do
    enroll(ANA, @postgres).update!(completed_at: Time.current)

    assert_equal [ "Rails", %w[ PostgreSQL Testes ] ], shown_to(ANA)
    assert_nil Learning::Showcase.new(ANA).continue

    with_preferences(ANA, learning_topics: %w[ testing ]) do
      assert_equal [ "Testes", %w[ PostgreSQL Rails ] ], shown_to(ANA)
    end
  end

  test "a visitor sees the first course of the catalog, and nobody else's progress" do
    enroll(ANA, @rails)

    assert_equal [ "PostgreSQL", %w[ Rails Testes ] ], shown_to(nil)
    assert_equal [ [ :available, nil ] ], items_of(nil).map { [ it.stage, it.progress ] }.uniq
  end

  test "highlights nothing to who has finished or teaches every course" do
    [ @postgres, @rails ].each { enroll(ANA, it).update!(completed_at: Time.current) }
    @testing.course_instructors.create!(user_id: ANA)

    assert_equal [ nil, %w[ PostgreSQL Rails Testes ] ], shown_to(ANA)
  end

  test "leaves out drafts and archived courses, even one in progress" do
    create_course(title: "Rascunho", status: "draft")
    travel_to(1.day.ago) { enroll(ANA, @postgres) }
    enroll(ANA, @rails)
    @rails.archived!

    assert_equal [ "PostgreSQL", %w[ Testes ] ], shown_to(ANA)

    @postgres.archived!
    assert_equal [ "Testes", [] ], shown_to(ANA)
    assert_nil Learning::Showcase.new(ANA).continue
  end

  test "each course tells the stage and the progress of the person" do
    travel_to(1.day.ago) { enroll(ANA, @postgres) }
    travel_to(1.day.ago) { complete(@postgres.first_lesson) }
    enroll(ANA, @rails)
    enroll(ANA, @testing).update!(completed_at: Time.current)

    stages = items_of(ANA).to_h { [ it.course.title, [ it.stage, it.progress.completed, it.progress.total ] ] }
    assert_equal({ "Rails" => [ :in_progress, 0, 2 ], "PostgreSQL" => [ :in_progress, 1, 4 ], "Testes" => [ :completed, 0, 2 ] }, stages)
  end

  test "brings who teaches each course, in the order they were chosen" do
    @rails.course_instructors.create!(user_id: OTHER_INSTRUCTOR)

    taught = items_of(nil).to_h { [ it.course.title, it.instructors.map(&:id) ] }
    assert_equal [ [ INSTRUCTOR ], [ INSTRUCTOR, OTHER_INSTRUCTOR ] ], taught.values_at("PostgreSQL", "Rails")
  end

  test "is empty without a published course" do
    assert_not_predicate Learning::Showcase.new(ANA), :empty?
    Learning::Course.update_all(status: "archived")

    assert_predicate Learning::Showcase.new(ANA), :empty?
    assert_equal [ nil, [] ], shown_to(ANA)
  end

  private
    def shown_to(user_id) = Learning::Showcase.new(user_id).then { [ it.highlight&.course&.title, it.others.map { |item| item.course.title } ] }

    def items_of(user_id) = Learning::Showcase.new(user_id).then { [ it.highlight, *it.others ].compact }

    def complete(lesson) = assert(Learning::LessonProgress.complete(user_id: ANA, lesson:))
end
