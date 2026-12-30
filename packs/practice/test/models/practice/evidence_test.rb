require "test_helper"
require_relative "../../incident_factory"

# O quadro de evidências: quem publica, o quê, até quando, e o que cada um vê.
class Practice::EvidenceTest < ActiveSupport::TestCase
  include IncidentFactory

  WEDNESDAY = MONDAY + 2

  setup do
    travel_to at(WEDNESDAY)
    @incident = create_incident
    @first, @second, @third, @fourth = @incident.clues.to_a
    @cause, @actual = @incident.causes.to_a
    open_clue(ANA, @first)
    guess(ANA, @incident, @cause)
  end

  test "without a guess, the board gives nothing, not even how many there are" do
    publish(ANA, @incident, clue: @first, cause: @cause)
    open_clue(BETO, @first)

    assert_nil investigation_of(BETO, @incident).board
    assert_nil investigation_of(99, @incident).board

    travel_to @incident.closes_at

    assert_nil investigation_of(BETO, @incident).board
  end

  test "the board opens with the guess, or with the diagnosis after the week" do
    publish(ANA, @incident, clue: @first, cause: @cause)
    guess(BETO, @incident, @actual)

    assert_equal [ 1, 0, 0, 0 ], sizes(BETO)

    travel_to @incident.closes_at
    diagnose(99, @incident, @cause)

    assert_equal [ 1, 0, 0, 0 ], sizes(99)
  end

  test "an evidence says what the clue shows about the cause, in one line, as it was written" do
    evidence = publish(ANA, @incident, clue: @first, cause: @cause, stance: "rules_out", body: " <b>Não</b>\r\n é **isto**\0. ")

    assert evidence.persisted?
    assert_equal [ [ "rules_out", "<b>Não</b> é **isto**.", "log", "Pista 1" ] ],
      entries(ANA).map { [ it.stance, it.body, it.clue_kind, it.clue_title ] }
  end

  test "takes up to 280 letters" do
    assert publish(ANA, @incident, clue: @first, cause: @cause, body: "é" * 280).persisted?

    refused = publish(ANA, @incident, clue: @first, cause: @actual, body: "é" * 281)

    assert_equal({ body: [ "Use até 280 letras" ] }, refused.errors.messages)
    assert_equal 1, Practice::Evidence.count
  end

  test "each missing choice is an error of its own, and the rest stays filled in" do
    empty = publish(ANA, @incident, clue: nil, cause: nil, stance: nil, body: " \n ")

    assert_equal %i[ body cause clue stance ], empty.errors.attribute_names.sort
    assert_equal [ 1 ] * 4, empty.errors.messages.values.map(&:size)

    refused = publish(ANA, @incident, clue: @first, cause: @cause, stance: "maybe", body: "Porque sim.")

    assert_equal [ [ :stance ], @first.id, @cause.id, "Porque sim." ],
      [ refused.errors.attribute_names, refused.clue_id, refused.cause_id, refused.body ]
    assert_equal 0, Practice::Evidence.count
  end

  test "only who gave a guess publishes" do
    open_clue(BETO, @first)

    assert_raises(Practice::NoAccess) { publish(BETO, @incident, clue: @first, cause: @cause) }
    assert_raises(Practice::NoAccess) { publish(99, @incident, clue: @first, cause: @cause) }
    assert_equal 0, Practice::Evidence.count
  end

  test "an incident that is not out does not exist" do
    future = create_incident(published_on: NEXT_MONDAY)

    assert_raises(ActiveRecord::RecordNotFound) { publish(ANA, future, clue: future.clues.first, cause: future.causes.first) }
  end

  test "only a clue that is out, that the person opened, of this incident" do
    other = create_incident(published_on: MONDAY - 7)
    open_clue(ANA, other.clues.first)
    open_clue(BETO, @second)
    # Aberta antes de as pistas saírem uma por dia.
    investigation_of(ANA, @incident).clue_openings.create!(clue: @fourth)

    [ @second, @fourth, other.clues.first ].each do |clue|
      assert_equal [ :clue ], publish(ANA, @incident, clue:, cause: @cause).errors.attribute_names
    end
    assert_equal 0, Practice::Evidence.count
  end

  test "only a cause of this incident" do
    other = create_incident(published_on: MONDAY - 7)

    assert_equal [ :cause ], publish(ANA, @incident, clue: @first, cause: other.causes.first).errors.attribute_names
    assert_equal 0, Practice::Evidence.count
  end

  test "a clue is linked to a cause once by each person, and to other causes too" do
    publish(ANA, @incident, clue: @first, cause: @cause)

    repeated = publish(ANA, @incident, clue: @first, cause: @cause, body: "Outra frase.")

    assert_equal({ base: [ "Você já ligou esta pista a esta causa" ] }, repeated.errors.messages)
    assert_equal "Outra frase.", repeated.body
    assert_not repeated.persisted?

    assert publish(ANA, @incident, clue: @first, cause: @actual).persisted?
    open_clue(BETO, @first)
    guess(BETO, @incident, @cause)
    assert publish(BETO, @incident, clue: @first, cause: @cause).persisted?
    assert_equal 3, Practice::Evidence.count
  end

  test "the database also refuses the same clue and cause twice" do
    evidence = publish(ANA, @incident, clue: @first, cause: @cause)

    assert_raises(ActiveRecord::RecordNotUnique) { evidence.dup.save! }
  end

  test "sending the same evidence again gives the one that exists" do
    first = publish(ANA, @incident, clue: @first, cause: @cause, body: "Porque  sim.")

    assert_equal first, publish(ANA, @incident, clue: @first, cause: @cause, body: "Porque sim. ")
    assert_equal 1, Practice::Evidence.count
  end

  test "publishes until Sunday, and then not even who has a guess" do
    travel_to @incident.closes_at - 1.second
    assert publish(ANA, @incident, clue: @first, cause: @cause).persisted?

    travel_to @incident.closes_at
    late = publish(ANA, @incident, clue: @first, cause: @actual, body: "Tarde demais.")

    assert_equal({ base: [ "A semana deste incidente acabou" ] }, late.errors.messages)
    assert_equal "Tarde demais.", late.body
    assert_equal 1, Practice::Evidence.count
  end

  test "the causes come in the order of the case, and each one by day of the clue and then the oldest first" do
    [ @second, @third ].each { open_clue(ANA, it) }
    [ BETO, 99 ].each do |id|
      open_clue(id, @first)
      guess(id, @incident, @actual)
    end
    publish(ANA, @incident, clue: @third, cause: @actual, body: "c")
    publish(ANA, @incident, clue: @second, cause: @actual, body: "b")
    travel 1.minute
    publish(99, @incident, clue: @first, cause: @actual, body: "a1")
    travel 1.minute
    publish(BETO, @incident, clue: @first, cause: @actual, body: "a2")
    publish(ANA, @incident, clue: @first, cause: @cause, body: "z")

    board = investigation_of(ANA, @incident).board

    assert_equal [ "Causa 1", "Causa 2", "Causa 3", "Causa 4" ], board.groups.map { it.cause.description }
    assert_equal [ %w[ z ], %w[ a1 a2 b c ], [], [] ], board.groups.map { |group| group.entries.map(&:body) }
  end

  test "the board has only the evidences of its incident" do
    travel_to at(MONDAY - 7)
    other = create_incident(published_on: MONDAY - 7)
    open_clue(ANA, other.clues.first)
    guess(ANA, other, other.causes.first)
    publish(ANA, other, clue: other.clues.first, cause: other.causes.first)
    travel_to at(WEDNESDAY)

    assert investigation_of(ANA, @incident).board.empty?
  end

  test "who wrote comes with the name and what they do, and nothing says their guess" do
    rosa = Identity::Profile.new(id: 77, name: "Rosa Lima", headline: "Backend", current_work: nil)
    [ rosa.id, BETO ].each do |id|
      open_clue(id, @first)
      guess(id, @incident, @cause)
      publish(id, @incident, clue: @first, cause: @actual)
    end

    # A outra conta não existe mais.
    assert_equal [ rosa, nil ], with_profiles(rosa) { entries(ANA) }.map(&:author)
    assert_equal %i[ id stance body clue_kind clue_title author editable removable ], Practice::Investigation::Entry.members
  end

  test "who wrote changes the sentence and what the clue says until Sunday, and the clue and the cause stay" do
    evidence = publish(ANA, @incident, clue: @first, cause: @cause)
    travel_to @incident.closes_at - 1.second

    assert evidence.edit(user_id: ANA, stance: "rules_out", body: " Mudei\nde ideia. ")
    assert_equal [ "rules_out", "Mudei de ideia.", @first.id, @cause.id ],
      evidence.reload.attributes.values_at("stance", "body", "clue_id", "cause_id")
  end

  test "an edit with an error changes nothing and keeps what was typed" do
    evidence = publish(ANA, @incident, clue: @first, cause: @cause)

    assert_not evidence.edit(user_id: ANA, stance: nil, body: "é" * 281)
    assert_equal %i[ body stance ], evidence.errors.attribute_names.sort
    assert_equal "é" * 281, evidence.body
    assert_equal [ "points_to", "Porque sim." ], evidence.reload.then { [ it.stance, it.body ] }
  end

  test "an edit after the week changes nothing and keeps what was typed" do
    evidence = publish(ANA, @incident, clue: @first, cause: @cause)
    travel_to @incident.closes_at

    assert_not evidence.edit(user_id: ANA, stance: "rules_out", body: "Tarde demais.")
    assert_equal [ "A semana deste incidente acabou" ], evidence.errors[:base]
    assert_equal "Tarde demais.", evidence.body
    assert_equal [ "points_to", "Porque sim." ], evidence.reload.then { [ it.stance, it.body ] }
  end

  test "who wrote deletes it at any time, and can link the clue to the cause again" do
    evidence = publish(ANA, @incident, clue: @first, cause: @cause)
    evidence.remove(user_id: ANA)

    assert_equal 0, Practice::Evidence.count
    other = publish(ANA, @incident, clue: @first, cause: @cause, body: "Outra.")
    assert other.persisted?

    travel_to @incident.closes_at + 30.days
    other.remove(user_id: ANA)

    assert_equal 0, Practice::Evidence.count
  end

  test "an evidence deleted in another tab can no longer be changed" do
    evidence = publish(ANA, @incident, clue: @first, cause: @cause)
    Practice::Evidence.find(evidence.id).remove(user_id: ANA)

    assert_raises(ActiveRecord::RecordNotFound) { evidence.edit(user_id: ANA, stance: "rules_out", body: "Outra.") }
    assert_raises(ActiveRecord::RecordNotFound) { evidence.remove(user_id: ANA) }
  end

  test "nobody else changes or deletes it" do
    evidence = publish(ANA, @incident, clue: @first, cause: @cause)
    guess(BETO, @incident, @cause)

    assert_raises(Practice::NoAccess) { evidence.edit(user_id: BETO, stance: "rules_out", body: "Outra.") }
    assert_raises(Practice::NoAccess) { evidence.remove(user_id: BETO) }
    assert_equal [ "points_to", "Porque sim." ], evidence.reload.then { [ it.stance, it.body ] }
  end

  test "the board offers to edit and delete only to who wrote, and only to delete after the week" do
    publish(ANA, @incident, clue: @first, cause: @cause)
    guess(BETO, @incident, @cause)
    offered = -> { [ ANA, BETO ].map { |id| entries(id).map { [ it.editable, it.removable ] } } }

    assert_equal [ [ [ true, true ] ], [ [ false, false ] ] ], offered.call

    travel_to @incident.closes_at

    assert_equal [ [ [ false, true ] ], [ [ false, false ] ] ], offered.call
  end

  private
    def at(day) = day.in_time_zone.change(hour: 10)

    def entries(user_id) = investigation_of(user_id, @incident).board.groups.flat_map(&:entries)

    def with_profiles(*profiles)
      original = Identity.method(:profiles)
      Identity.define_singleton_method(:profiles) { |ids| profiles.select { it.id.in?(ids) } }
      yield
    ensure
      Identity.define_singleton_method(:profiles, original)
    end

    def sizes(user_id) = investigation_of(user_id, @incident).board.groups.map { it.entries.size }
end
