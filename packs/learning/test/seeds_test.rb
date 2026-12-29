require "test_helper"

# Os cursos de demonstração, com as contas de que eles precisam.
class Learning::SeedsTest < ActiveSupport::TestCase
  setup { seed }

  test "each course has its topic" do
    assert_equal({ "PostgreSQL: índices e planos de execução" => "postgresql",
      "Rails: filas, Hotwire e arquitetura" => "rails" }, topics)
  end

  test "running again with any course creates and changes nothing" do
    first, second = Learning::Course.order(:id).to_a
    first.update!(title: "Outro título", topic: nil)
    first.sections.first.update!(title: "Outro módulo")
    first.lessons.last.destroy!
    second.enrollments.first.destroy!
    assert_no_changes(-> { everything }) { seed }

    [ Learning::DecisionAnswer, Learning::DecisionOption, Learning::DecisionPoint, Learning::LessonProgress, Learning::Enrollment,
      Learning::Lesson, Learning::Section, Learning::CourseInstructor ].each(&:delete_all)
    Learning::Course.where.not(id: first).delete_all
    first.draft!
    assert_no_changes(-> { everything }) { seed }
  end

  test "enrolls only fictitious members, once, and nobody who teaches the course" do
    [ 5, 4 ].zip(Learning::Course.order(:id)) do |count, course|
      members = course.enrollments.pluck(:user_id)
      assert_equal [ count, count ], [ members.size, members.uniq.size ]
      assert_empty members - fictitious
      assert_empty members & course.instructor_ids
    end
  end

  test "creates a decision in three lessons of the two courses, and at least two options of each have answers" do
    decisions = Learning::DecisionPoint.order(:id).to_a
    assert_equal 3, decisions.map(&:lesson_id).uniq.size
    assert_equal Learning::Course.ids.sort, decisions.map { it.lesson.course.id }.uniq.sort

    decisions.each do |decision|
      assert decision.valid? && decision.applies?
      assert_operator decision.answers.distinct.count(:decision_option_id), :>=, 2
      people = decision.answers.pluck(:user_id)
      assert_empty people - decision.lesson.course.enrollments.pluck(:user_id)
      assert_empty people - fictitious
    end
  end

  test "leaves the enrollment and the progress of a real account as they are" do
    ana = 1_000_000
    course = Learning::Course.order(:id).first
    course.start(ana)
    before = Learning::Enrollment.where(user_id: ana).map(&:attributes)
    seed

    assert_equal before, Learning::Enrollment.where(user_id: ana).map(&:attributes)
  end

  private
    def seed = %w[ identity learning ].each { load Rails.root.join("packs/#{it}/db/seeds.rb") }

    def everything
      [ Learning::Course, Learning::CourseInstructor, Learning::Section, Learning::Lesson, Learning::Enrollment,
        Learning::DecisionPoint, Learning::DecisionOption, Learning::DecisionAnswer, Learning::LessonProgress ]
        .map { it.order(:id).map(&:attributes) }
    end

    def fictitious
      %w[ bruna caio dalva elias fernanda gil helena igor ].map { Identity.profile_by_email("#{it}.membro@example.com").id }
    end

    def topics = Learning::Course.order(:id).pluck(:title, :topic).to_h
end
