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
    Practice::ClueOpening.delete_all
    Practice::Investigation.delete_all
    Practice::Incident.destroy_all
    travel_to Time.zone.local(2027, 1, 3, 23, 59)
    seed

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

    def snapshot
      [ Practice::Incident, Practice::Clue, Practice::Cause, Practice::Investigation, Practice::ClueOpening ]
        .map { |model| model.order(:id).map(&:attributes) }
    end
end
