require "test_helper"
require_relative "incident_factory"

class PracticeTest < ActiveSupport::TestCase
  include IncidentFactory
  include PreferencesTestHelper

  setup { travel_to Time.zone.local(2026, 12, 30, 10) }

  test "shows the incident of this week with where the person is, even when finished" do
    incident = create_incident
    create_incident(published_on: MONDAY - 7)
    assert_equal Practice::WeeklyIncident.new(id: incident.id, title: "Checkout lento", this_week: true,
      state: :not_started, opened_clues: 0, clues_count: 3, comes_first: false), Practice.weekly_incident(ANA)

    open_clue(ANA, incident.clues.first)
    assert_equal :investigating, Practice.weekly_incident(ANA).state

    diagnose(ANA, incident, incident.causes.first)
    assert_equal [ incident.id, :diagnosed ], Practice.weekly_incident(ANA).then { [ it.id, it.state ] }
    assert_equal :not_started, Practice.weekly_incident(BETO).state
  end

  test "tells how many clues the person opened, and how many there are" do
    incident = create_incident(clues: 5)
    create_incident(published_on: MONDAY - 7, clues: 2).then { open_clue(ANA, it.clues.first) }
    assert_equal [ 0, 5 ], clues_of(ANA)

    incident.clues.first(2).each { open_clue(ANA, it) }
    open_clue(ANA, incident.clues.first)
    assert_equal [ 2, 5 ], clues_of(ANA)
    assert_equal [ 0, 5 ], clues_of(BETO)
  end

  test "the week goes until sunday night" do
    this_week = create_incident
    next_week = create_incident(published_on: MONDAY + 7)

    travel_to Time.zone.local(2027, 1, 3, 23, 59)
    assert_equal [ this_week.id, true ], shown_to(ANA)

    travel_to Time.zone.local(2027, 1, 4)
    assert_equal [ next_week.id, true ], shown_to(ANA)
  end

  test "in a week without one, shows the newest the person has not finished, as of another week" do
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

  test "comes first for who has less than 1 hour, until finished" do
    incident = create_incident

    with_preferences(ANA, weekly_time: "under_1h") do
      assert Practice.weekly_incident(ANA).comes_first
      assert_not Practice.weekly_incident(BETO).comes_first

      open_clue(ANA, incident.clues.first)
      assert Practice.weekly_incident(ANA).comes_first

      diagnose(ANA, incident, incident.causes.first)
      assert_not Practice.weekly_incident(ANA).comes_first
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

  private
    def clues_of(user_id) = Practice.weekly_incident(user_id).then { [ it.opened_clues, it.clues_count ] }

    def shown_to(user_id) = Practice.weekly_incident(user_id).then { [ it.id, it.this_week ] }
end
