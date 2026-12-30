require "test_helper"
require_relative "incident_factory"

class PracticeTest < ActiveSupport::TestCase
  include IncidentFactory
  include PreferencesTestHelper

  setup { travel_to Time.zone.local(2026, 12, 30, 10) }

  test "shows the incident of this week with where the person is, even with the guess given" do
    incident = create_incident
    create_incident(published_on: MONDAY - 7)
    assert_equal Practice::WeeklyIncident.new(id: incident.id, title: "Checkout lento", this_week: true,
      state: :not_started, opened_clues: 0, clues_count: 3, next_clue_on: MONDAY + 3, comes_first: false), Practice.weekly_incident(ANA)

    open_clue(ANA, incident.clues.first)
    assert_equal :investigating, Practice.weekly_incident(ANA).state

    guess(ANA, incident, incident.causes.first)
    assert_equal [ incident.id, :guessed ], Practice.weekly_incident(ANA).then { [ it.id, it.state ] }
    assert_equal :not_started, Practice.weekly_incident(BETO).state
  end

  test "tells how many clues the person opened, and how many already came out" do
    incident = create_incident
    create_incident(published_on: MONDAY - 7).then { open_clue(ANA, it.clues.first) }
    assert_equal [ 0, 3 ], clues_of(ANA)

    incident.clues.first(2).each { open_clue(ANA, it) }
    open_clue(ANA, incident.clues.first)
    assert_equal [ 2, 3 ], clues_of(ANA)
    assert_equal [ 0, 3 ], clues_of(BETO)
  end

  test "a clue opened before it had a day does not count until it comes out" do
    incident = create_incident
    open_clue(ANA, incident.clues.first).clue_openings.create!(clue: incident.clues.fourth)
    assert_equal [ 1, 3 ], clues_of(ANA)

    travel_to Time.zone.local(2026, 12, 31)
    assert_equal [ 2, 4 ], clues_of(ANA)
  end

  test "tells the day of the next clue, until the last one comes out" do
    create_incident
    next_days = (0..6).map { |days| travel_to((MONDAY + days).in_time_zone) { Practice.weekly_incident(ANA).next_clue_on } }

    assert_equal [ MONDAY + 1, MONDAY + 2, MONDAY + 3, MONDAY + 4, nil, nil, nil ], next_days
  end

  test "of another week, every clue is out" do
    create_incident(published_on: MONDAY - 7)

    assert_equal [ 5, nil ], Practice.weekly_incident(ANA).then { [ it.clues_count, it.next_clue_on ] }
  end

  test "the week goes until sunday night" do
    this_week = create_incident
    next_week = create_incident(published_on: MONDAY + 7)

    travel_to Time.zone.local(2027, 1, 3, 23, 59)
    assert_equal [ this_week.id, true ], shown_to(ANA)

    travel_to Time.zone.local(2027, 1, 4)
    assert_equal [ next_week.id, true ], shown_to(ANA)
  end

  test "in a week without one, shows the newest the person has not answered, as of another week" do
    newest, oldest = create_incident(published_on: MONDAY - 7), create_incident(published_on: MONDAY - 14)
    assert_equal [ newest.id, false ], shown_to(ANA)

    diagnose(ANA, newest, newest.causes.first)
    assert_equal [ oldest.id, false ], shown_to(ANA)
    assert_equal [ newest.id, false ], shown_to(BETO)

    diagnose(ANA, oldest, oldest.causes.first)
    assert_nil Practice.weekly_incident(ANA)
  end

  test "has nothing to show before the first incident comes out" do
    create_incident(published_on: MONDAY + 7)

    assert_nil Practice.weekly_incident(ANA)
  end

  test "comes first for who has less than 1 hour, until the guess" do
    incident = create_incident

    with_preferences(ANA, weekly_time: "under_1h") do
      assert Practice.weekly_incident(ANA).comes_first
      assert_not Practice.weekly_incident(BETO).comes_first

      open_clue(ANA, incident.clues.first)
      assert Practice.weekly_incident(ANA).comes_first

      assert Practice.weekly_incident(ANA).pending?

      guess(ANA, incident, incident.causes.first)
      assert_not Practice.weekly_incident(ANA).comes_first
      assert_not Practice.weekly_incident(ANA).pending?
    end
  end

  test "one of another week comes first too" do
    create_incident(published_on: MONDAY - 7)

    with_preferences(ANA, weekly_time: "under_1h") do
      assert_equal [ false, true ], Practice.weekly_incident(ANA).then { [ it.this_week, it.comes_first ] }
    end
  end

  test "does not come first for who has more time or did not say" do
    create_incident

    [ "from_1h_to_3h", "over_3h", nil ].each do |weekly_time|
      with_preferences(ANA, weekly_time:) { assert_not Practice.weekly_incident(ANA).comes_first, weekly_time.inspect }
    end
  end

  test "from the next monday, tells who guessed that the cause came out, until they see it" do
    incident = create_incident
    create_incident(published_on: NEXT_MONDAY, title: "Fila parada")
    guess(ANA, incident, incident.causes.first)

    travel_to Time.zone.local(2027, 1, 3, 23, 59, 59)
    investigation_of(ANA, incident).see_result
    assert_nil Practice.revealed_incident(ANA)

    [ NEXT_MONDAY, NEXT_MONDAY + 21 ].each do |day|
      travel_to day.in_time_zone
      assert_equal Practice::RevealedIncident.new(id: incident.id, title: "Checkout lento"), Practice.revealed_incident(ANA)
    end

    investigation_of(ANA, incident).see_result
    assert_nil Practice.revealed_incident(ANA)
  end

  test "does not tell who only opened clues, nor who diagnosed after the week" do
    incident = create_incident
    open_clue(ANA, incident.clues.first)

    travel_to NEXT_MONDAY.in_time_zone
    diagnose(BETO, incident, incident.causes.first)

    assert_equal [ nil, nil ], [ ANA, BETO ].map { Practice.revealed_incident(it) }
  end

  test "with two causes to see, tells only of the newest" do
    older, newer = [ MONDAY, NEXT_MONDAY ].map do |published_on|
      create_incident(published_on:).tap { |incident| travel_to(published_on.in_time_zone) { guess(ANA, incident, incident.causes.first) } }
    end

    travel_to((NEXT_MONDAY + 7).in_time_zone)
    assert_equal newer.id, Practice.revealed_incident(ANA).id

    investigation_of(ANA, newer).see_result
    assert_equal older.id, Practice.revealed_incident(ANA).id
  end

  private
    def clues_of(user_id) = Practice.weekly_incident(user_id).then { [ it.opened_clues, it.clues_count ] }

    def shown_to(user_id) = Practice.weekly_incident(user_id).then { [ it.id, it.this_week ] }
end
