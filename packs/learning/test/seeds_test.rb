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

  private
    def seed = %w[ identity learning ].each { load Rails.root.join("packs/#{it}/db/seeds.rb") }

    def topics = Learning::Course.order(:id).pluck(:title, :topic).to_h
end
