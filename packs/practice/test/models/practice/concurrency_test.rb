require "test_helper"
require_relative "../../incident_factory"

# Dois envios ao mesmo tempo, cada um na sua conexão. Sem a transação que envolve os outros testes,
# porque uma conexão não vê o que a outra ainda não confirmou.
class Practice::ConcurrencyTest < ActiveSupport::TestCase
  include IncidentFactory

  self.use_transactional_tests = false

  setup do
    @incident = create_incident(published_on: Date.current.beginning_of_week)
    @clue = @incident.clues.first
    # Sexta-feira: todas as pistas já saíram.
    travel_to((@incident.published_on + 4).in_time_zone.change(hour: 10))
    @wrong, @actual = @incident.causes.to_a
  end

  teardown do
    [ Practice::ClueOpening, Practice::Investigation, Practice::Clue, Practice::Cause, Practice::Incident ].each(&:delete_all)
  end

  test "opening the same clue twice at once records it once and shows it in both" do
    results = while_uncommitted(-> { open_clue(ANA, @clue) }) { open_clue(ANA, @clue) }

    assert_equal [ "conteúdo 1" ] * 2, results.map { it.clues.first.body }
    assert_equal 1, Practice::Investigation.count
    assert_equal 1, Practice::ClueOpening.count
  end

  test "two first diagnoses at once keep the one that came first" do
    results = while_uncommitted(-> { diagnose(ANA, @incident, @wrong) }) { diagnose(ANA, @incident, @actual) }

    assert_equal [ "Causa 1" ] * 2, results.map { it.result.chosen_cause.description }
  end

  test "two diagnoses at once of someone already investigating keep the one that came first" do
    open_clue(ANA, @clue)

    results = while_uncommitted(-> { diagnose(ANA, @incident, @wrong) }) { diagnose(ANA, @incident, @actual) }

    assert_equal [ "Causa 1" ] * 2, results.map { it.result.chosen_cause.description }
  end

  test "a clue opened while the diagnosis is being recorded does not count" do
    open_clue(ANA, @clue)
    other = @incident.clues.second

    results = while_uncommitted(-> { diagnose(ANA, @incident, @wrong) }) { open_clue(ANA, other) }

    assert_equal "conteúdo 2", results.last.clues.second.body
    assert_equal [ @clue.id ], Practice::ClueOpening.pluck(:clue_id)
  end

  test "a diagnosis sent while a clue is being opened counts that clue" do
    while_uncommitted(-> { open_clue(ANA, @clue) }) { diagnose(ANA, @incident, @wrong) }

    assert_equal [ @clue.id ], Practice::ClueOpening.pluck(:clue_id)
    assert investigation_of(ANA, @incident).diagnosed?
  end

  private
    # Roda o bloco enquanto first já gravou, mas ainda não confirmou. É o pior momento para ele.
    def while_uncommitted(first, &block)
      second = nil
      result = ApplicationRecord.transaction do
        first.call.tap do
          second = Thread.new { ApplicationRecord.connection_pool.with_connection(&block) }
          wait_until_blocked
        end
      end

      [ result, second.value ]
    end

    def wait_until_blocked
      100.times do
        waiting = ApplicationRecord.uncached do
          ApplicationRecord.connection.select_value("SELECT COUNT(*) FROM pg_locks WHERE NOT granted")
        end
        return if waiting.positive?
        sleep 0.02
      end
      flunk "The second request never waited for the first"
    end
end
