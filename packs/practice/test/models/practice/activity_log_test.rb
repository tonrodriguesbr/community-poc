require "test_helper"
require_relative "../../incident_factory"

# O que o mapa do Início conta e lista em Practice.
class Practice::ActivityLogTest < ActiveSupport::TestCase
  include IncidentFactory

  TUESDAY = MONDAY + 1
  WEEK = MONDAY..(MONDAY + 6)

  setup do
    travel_to at(MONDAY, 10)
    @incident = create_incident
  end

  test "several clues of an incident in the same day count once" do
    thursday = MONDAY + 3
    travel_to(at(thursday, 10)) { @incident.clues.first(4).each { open_clue(ANA, it) } }

    assert_equal({ thursday => 1 }, counts)
    assert_equal [ Practice::Activity.new(kind: :investigated_incident, incident_id: @incident.id, title: "Checkout lento") ], list(thursday)
  end

  test "clues and guess in the same day count once, as a diagnosis" do
    open_clue(ANA, @incident.clues.first)
    guess(ANA, @incident, @incident.causes.first)

    assert_equal({ MONDAY => 1 }, counts)
    assert_equal [ :diagnosed_incident ], list(MONDAY).map(&:kind)
  end

  test "clues in one day and the guess in the next count one in each, in São Paulo" do
    travel_to(at(MONDAY, 23, 59)) { open_clue(ANA, @incident.clues.first) }
    travel_to(at(TUESDAY, 0, 1)) { guess(ANA, @incident, @incident.causes.first) }

    assert_equal({ MONDAY => 1, TUESDAY => 1 }, counts)
    assert_equal %i[ investigated_incident diagnosed_incident ], [ MONDAY, TUESDAY ].flat_map { list(it) }.map(&:kind)
  end

  test "a guess without any clue counts" do
    guess(ANA, @incident, @incident.causes.first)

    assert_equal({ MONDAY => 1 }, counts)
  end

  test "a clue opened after the guess counts in its day, and changing the guess does not" do
    guess(ANA, @incident, @incident.causes.first)
    travel_to(at(TUESDAY, 10)) { open_clue(ANA, @incident.clues.first) }
    travel_to(at(MONDAY + 3, 10)) { guess(ANA, @incident, @incident.causes.second) }

    assert_equal({ MONDAY => 1, TUESDAY => 1 }, counts)
    assert_equal %i[ diagnosed_incident investigated_incident ], [ MONDAY, TUESDAY ].flat_map { list(it) }.map(&:kind)
  end

  test "an evidence counts in its day, once with a clue or with the guess, and not after it is deleted" do
    clue, other = @incident.clues.first(2)
    cause = @incident.causes.first
    open_clue(ANA, clue)
    guess(ANA, @incident, cause)
    publish(ANA, @incident, clue:, cause:)
    travel_to(at(TUESDAY, 10)) do
      open_clue(ANA, other)
      publish(ANA, @incident, clue: other, cause:)
    end
    evidence = travel_to(at(MONDAY + 2, 10)) { publish(ANA, @incident, clue:, cause: @incident.causes.second) }

    assert_equal({ MONDAY => 1, TUESDAY => 1, MONDAY + 2 => 1 }, counts)
    assert_equal %i[ diagnosed_incident investigated_incident investigated_incident ], (MONDAY..MONDAY + 2).flat_map { list(it) }.map(&:kind)

    evidence.remove(user_id: ANA)

    assert_equal({ MONDAY => 1, TUESDAY => 1 }, counts)
  end

  test "each incident of the day counts, as it was worked on" do
    other = create_incident(published_on: MONDAY - 7, title: "Fila parada")
    open_clue(ANA, @incident.clues.first)
    diagnose(ANA, other, other.causes.first)

    assert_equal({ MONDAY => 2 }, counts)
    assert_equal [ [ :investigated_incident, "Checkout lento" ], [ :diagnosed_incident, "Fila parada" ] ],
      list(MONDAY).map { [ it.kind, it.title ] }
  end

  test "opening the same clue again does not count again" do
    open_clue(ANA, @incident.clues.first)
    travel_to(at(TUESDAY, 10)) { open_clue(ANA, @incident.clues.first) }

    assert_equal({ MONDAY => 1 }, counts)
  end

  test "says nothing of the causes" do
    assert_equal %i[ kind incident_id title ], Practice::Activity.members
  end

  test "each person has only their own" do
    open_clue(ANA, @incident.clues.first)
    guess(BETO, @incident, @incident.causes.first)

    assert_equal [ [ :investigated_incident ], [ :diagnosed_incident ], [] ], [ ANA, BETO, 99 ].map { |id| list(MONDAY, user_id: id).map(&:kind) }
    assert_equal [ { MONDAY => 1 }, { MONDAY => 1 }, {} ], [ ANA, BETO, 99 ].map { counts(it) }
  end

  private
    def at(day, hour, minute = 0) = day.in_time_zone.change(hour:, min: minute)

    def counts(user_id = ANA) = Practice.activity_counts(user_id:, days: WEEK)

    def list(day, user_id: ANA) = Practice.activities(user_id:, day:)
end
