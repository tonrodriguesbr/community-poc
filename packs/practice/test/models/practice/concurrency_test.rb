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
    # Depois da semana: todas as pistas já saíram, e o diagnóstico é definitivo.
    travel_to @incident.closes_at + 10.hours
    @wrong, @actual = @incident.causes.to_a
  end

  teardown do
    [ Practice::Evidence, Practice::ClueOpening, Practice::Investigation, Practice::Clue, Practice::Cause, Practice::Incident ].each(&:delete_all)
  end

  test "opening the same clue twice at once records it once and shows it in both" do
    results = while_uncommitted(-> { open_clue(ANA, @clue) }) { open_clue(ANA, @clue) }

    assert_equal [ "conteúdo 1" ] * 2, results.map { it.clues.first.body }
    assert_equal 1, Practice::Investigation.count
    assert_equal 1, Practice::ClueOpening.count
  end

  test "two first guesses at once leave one investigation, with the first and the last" do
    during_the_week do
      while_uncommitted(-> { guess(ANA, @incident, @wrong) }) { guess(ANA, @incident, @actual) }
    end

    assert_equal [ [ @wrong.id, @actual.id ] ], Practice::Investigation.pluck(:first_cause_id, :cause_id)
  end

  test "a clue opened while the guess is being recorded counts" do
    during_the_week do
      while_uncommitted(-> { guess(ANA, @incident, @wrong) }) { open_clue(ANA, @clue) }
    end

    assert_equal [ @clue.id ], Practice::ClueOpening.pluck(:clue_id)
  end

  test "a guess that waited past the end of the week is not recorded" do
    during_the_week { open_clue(ANA, @clue) }
    travel_to @incident.closes_at - 1.second

    results = while_uncommitted(-> { open_clue(ANA, @clue) }, before_commit: -> { travel_to @incident.closes_at }) { guess(ANA, @incident, @wrong) }

    assert_not results.last.answered?
    assert_equal [ nil ], Practice::Investigation.pluck(:cause_id)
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

  test "the same evidence sent twice at once is published once and accepted in both" do
    results = during_the_week do
      open_clue(ANA, @clue)
      guess(ANA, @incident, @wrong)
      while_uncommitted(-> { publish(ANA, @incident, clue: @clue, cause: @wrong) }) { publish(ANA, @incident, clue: @clue, cause: @wrong) }
    end

    assert_equal [ [] ] * 2, results.map { it.errors.full_messages }
    assert_equal [ Practice::Evidence.sole ] * 2, results
  end

  test "an evidence that waited past the end of the week is not published" do
    during_the_week do
      open_clue(ANA, @clue)
      guess(ANA, @incident, @wrong)
    end
    travel_to @incident.closes_at - 1.second

    results = while_uncommitted(-> { guess(ANA, @incident, @actual) }, before_commit: -> { travel_to @incident.closes_at }) { publish(ANA, @incident, clue: @clue, cause: @wrong) }

    assert_equal [ "A semana deste incidente acabou" ], results.last.errors[:base]
    assert_equal 0, Practice::Evidence.count
  end

  private
    def during_the_week(&) = travel_to(@incident.published_on.in_time_zone.change(hour: 10), &)

    # Roda o bloco enquanto first já gravou, mas ainda não confirmou. É o pior momento para ele. before_commit
    # roda com o bloco já à espera.
    def while_uncommitted(first, before_commit: -> { }, &block)
      second = nil
      result = ApplicationRecord.transaction do
        first.call.tap do
          second = Thread.new { ApplicationRecord.connection_pool.with_connection(&block) }
          wait_until_blocked
          before_commit.call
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
