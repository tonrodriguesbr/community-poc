require "test_helper"

# Os cursos de demonstração, com as contas de que eles precisam.
class Learning::SeedsTest < ActiveSupport::TestCase
  setup { seed }

  test "each course has its topic" do
    assert_equal({ "PostgreSQL: índices e planos de execução" => "postgresql",
      "Rails: filas, Hotwire e arquitetura" => "rails" }, topics)
  end

  test "running again gives a topic to a course without one, and keeps the one it has" do
    first, second = Learning::Course.order(:id).to_a
    first.update!(topic: nil)
    second.update!(topic: "jobs")
    seed

    assert_equal %w[ postgresql jobs ], topics.values
  end

  test "enrolls only fictitious members, once, and nobody who teaches the course" do
    seed

    [ 5, 4 ].zip(Learning::Course.order(:id)) do |count, course|
      members = course.enrollments.pluck(:user_id)
      assert_equal [ count, count ], [ members.size, members.uniq.size ]
      assert_empty members - fictitious
      assert_empty members & course.instructor_ids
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

    def fictitious
      %w[ bruna caio dalva elias fernanda gil helena igor ].map { Identity.profile_by_email("#{it}.membro@example.com").id }
    end

    def topics = Learning::Course.order(:id).pluck(:title, :topic).to_h
end
