require "test_helper"
require_relative "../../incident_factory"

class Practice::IncidentTest < ActiveSupport::TestCase
  include IncidentFactory

  test "is published from midnight of its monday, in São Paulo" do
    incident = create_incident

    travel_to(Time.utc(2026, 12, 28, 2, 59, 59)) { assert_not_includes Practice::Incident.published, incident }
    travel_to(Time.utc(2026, 12, 28, 3, 0, 0)) { assert_includes Practice::Incident.published, incident }
    travel_to(Time.utc(2027, 3, 1)) { assert_includes Practice::Incident.published, incident }
  end

  test "requires title, situation and explanation" do
    %i[ title situation explanation published_on ].each do |field|
      assert_refused field, build_incident.tap { it[field] = nil }
    end
  end

  test "has exactly 5 clues, one for each day from monday to friday" do
    assert build_incident(clues: [ 5, 4, 3, 2, 1 ]).valid?

    [ [], 1..4, 1..6, [ 1, 2, 3, 4, 4 ], [ 1, 1, 2, 3, 4, 5 ], 0..4, 2..6, [ 1, 2, 3, 4, nil ] ].each do |clues|
      assert_refused :clues, build_incident(clues:)
    end
  end

  test "the database refuses a repeated clue position, or one out of the 5 days, that skips the model" do
    clue = create_incident.clues.first

    [ [ 2, ActiveRecord::RecordNotUnique ], [ 6, ActiveRecord::CheckViolation ], [ 0, ActiveRecord::CheckViolation ] ].each do |position, error|
      assert_raises(error) { ApplicationRecord.transaction(requires_new: true) { clue.update_column(:position, position) } }
    end
  end

  test "requires every clue complete" do
    assert_refused :clues, build_incident.tap { it.clues.first.body = " " }
    assert_refused :clues, build_incident.tap { it.clues.first.kind = "video" }
  end

  test "has from 4 to 6 causes" do
    [ 4, 6 ].each { |causes| assert build_incident(causes:).valid?, causes }
    [ 3, 7 ].each { |causes| assert_refused :causes, build_incident(causes:) }
  end

  test "has exactly one actual cause" do
    assert_refused :causes, build_incident(actual: [])
    assert_refused :causes, build_incident(actual: [ 1, 2 ])
  end

  test "the database refuses a second actual cause that skips the model" do
    incident = create_incident

    assert_raises(ActiveRecord::RecordNotUnique) { incident.causes.last.update_column(:actual, true) }
  end

  test "comes out on a monday, by the model and by the database" do
    tuesday = MONDAY + 1

    assert_refused :published_on, build_incident(published_on: tuesday)
    assert_raises(ActiveRecord::CheckViolation) { create_incident.update_column(:published_on, tuesday) }
  end

  test "is the only one on its date, by the model and by the database" do
    create_incident
    assert_refused :published_on, build_incident

    other = create_incident(published_on: MONDAY - 7)
    assert_raises(ActiveRecord::RecordNotUnique) { other.update_column(:published_on, MONDAY) }
  end

  private
    def assert_refused(field, incident)
      assert_not incident.valid?, field
      assert_includes incident.errors.attribute_names.map { it.to_s.split(".").first }, field.to_s
    end
end
