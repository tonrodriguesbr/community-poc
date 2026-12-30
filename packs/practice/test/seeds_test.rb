require "test_helper"

# Os dados de demonstração, com o seed inteiro: o de Practice usa as contas e os cursos dos outros.
class Practice::SeedsTest < ActiveSupport::TestCase
  MEMBERS = %w[ bruna caio dalva elias fernanda gil helena igor ].map { "#{it}.membro@example.com" }

  setup do
    travel_to Time.zone.local(2026, 12, 30, 10)
    seed
  end

  test "creates three incidents, the newest on the monday of this week" do
    dates = Practice::Incident.order(published_on: :desc).pluck(:published_on)

    assert_equal [ Date.new(2026, 12, 28), Date.new(2026, 12, 21), Date.new(2026, 12, 14) ], dates
    assert_equal 3, Practice::Incident.published.count
  end

  test "on a sunday, the newest is the one of the monday before" do
    seed_again_at Time.zone.local(2027, 1, 3, 23, 59)

    assert_equal Date.new(2026, 12, 28), Practice::Incident.maximum(:published_on)
  end

  test "each incident has its clues in the order of the week, and the one that solves it late" do
    assert_equal [
      [ "tempo de cada etapa do checkout", "travas e conexões do banco", "carga da campanha 87", "consulta do cupom", "definição da tabela de cupons" ],
      [ "servidor web, pedido 88213", "tempo de resposta do gateway", "worker de pagamentos", "painel do gateway, pedido 88213", "job de cobrança" ],
      [ "arquivos temporários", "disco por diretório", "arquivamento de WAL", "mudança de segunda-feira na infraestrutura", "slots de replicação" ]
    ], Practice::Incident.newest_first.map { it.clues.map(&:title) }
  end

  test "nothing is recorded in the future, nor a clue opened before its day" do
    assert_operator Practice::Investigation.maximum(:diagnosed_at), :<=, Time.current
    assert_operator Practice::ClueOpening.maximum(:created_at), :<=, Time.current
    assert_operator Practice::Evidence.maximum(:created_at), :<=, Time.current

    Practice::ClueOpening.includes(clue: :incident).find_each { assert_operator it.created_at.to_date, :>=, it.clue.released_on }
  end

  test "the actual cause is not always in the same position" do
    positions = Practice::Incident.all.map { it.actual_cause.position }

    assert_equal 3, positions.uniq.size
  end

  test "two incidents point to a published course" do
    courses = Learning.courses(Practice::Incident.pluck(:course_id).compact)

    assert_equal 2, courses.size
    assert courses.all?(&:published)
  end

  test "only the fictitious members have investigations, and every incident has whom to compare with" do
    members = MEMBERS.map { Identity.profile_by_email(it).id }

    assert_equal members.sort, Practice::Investigation.distinct.pluck(:user_id).sort
    Practice::Incident.find_each { assert_operator it.investigations.answered.count, :>=, 5 }
  end

  test "each past incident has guesses of its week, some changed, and a board with both sides" do
    Practice::Incident.newest_first.offset(1).each do |incident|
      guesses = incident.investigations.where(diagnosed_at: ...incident.closes_at)
      sides = evidences_of(incident).group_by(&:cause).transform_values { |list| list.map(&:stance).uniq.size }

      assert_operator guesses.count, :>=, 6
      assert_operator guesses.where("cause_id <> first_cause_id").count, :>=, 2
      assert_equal 2, sides[incident.actual_cause]
      assert_operator sides.except(incident.actual_cause).values.count(2), :>=, 1
    end
  end

  test "each evidence is of a clue its author had opened, after their guess and within the week" do
    Practice::Evidence.includes(:investigation).find_each do |evidence|
      opening = evidence.investigation.clue_openings.find_by!(clue: evidence.clue)

      assert_operator evidence.created_at, :>=, opening.created_at
      assert_operator evidence.created_at, :>=, evidence.investigation.diagnosed_at
      assert_operator evidence.created_at, :<, evidence.investigation.incident.closes_at
    end
  end

  test "on a monday, the incident of the week already has guesses, and evidences only of the first clue" do
    seed_again_at Time.zone.local(2026, 12, 28, 0, 5)
    incident = Practice::Incident.newest_first.first

    assert_operator incident.investigations.answered.count, :>=, 3
    assert_equal [ 1 ], evidences_of(incident).map { it.clue.position }.uniq
    assert_operator Practice::Evidence.maximum(:created_at), :<=, Time.current
  end

  test "running again, this week or later, changes nothing" do
    person = 1_000_000
    incident = Practice::Incident.order(:published_on).first
    Practice::Investigation.diagnose(incident.id, user_id: person, cause_id: incident.causes.first.id)
    before = snapshot

    seed
    assert_equal before, snapshot

    travel 1.week
    seed
    assert_equal before, snapshot
  end

  private
    def seed = load(Rails.root.join("db/seeds.rb"))

    # Como em um banco novo, em outro momento.
    def seed_again_at(time)
      [ Practice::Evidence, Practice::ClueOpening, Practice::Investigation ].each(&:delete_all)
      Practice::Incident.destroy_all
      travel_to time
      seed
    end

    def evidences_of(incident) = Practice::Evidence.where(investigation: incident.investigations).to_a

    def snapshot
      [ Practice::Incident, Practice::Clue, Practice::Cause, Practice::Investigation, Practice::ClueOpening, Practice::Evidence ]
        .map { |model| model.order(:id).map(&:attributes) }
    end
end
