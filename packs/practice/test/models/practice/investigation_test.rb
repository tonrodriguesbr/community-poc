require "test_helper"
require_relative "../../incident_factory"

class Practice::InvestigationTest < ActiveSupport::TestCase
  include IncidentFactory

  setup do
    travel_to Time.zone.local(2026, 12, 30, 10)
    @incident = create_incident
    @first, @second, @third = @incident.clues.to_a
    @wrong, @actual = @incident.causes.to_a
  end

  # Antes de responder

  test "looking at an incident records nothing" do
    investigation = investigation_of(ANA, @incident)
    investigation.clues
    investigation.options
    investigation.choose(@wrong.id)

    assert_nothing_recorded
  end

  test "shows the closed clues in order, without their content" do
    incident = create_incident(published_on: MONDAY - 7, clues: [ 4, 2, 5, 1, 3 ])
    incident.clues.second.update!(kind: "code")

    clues = investigation_of(ANA, incident).clues

    assert_equal [ "Pista 1", "Pista 2", "Pista 3", "Pista 4", "Pista 5" ], clues.map(&:title)
    assert_equal %w[ log code log log log ], clues.map(&:kind)
    assert_equal [ nil ], clues.map(&:body).uniq
    assert clues.none?(&:open?)
  end

  # Uma pista por dia

  test "releases a clue per day, from monday to friday, at midnight in São Paulo" do
    { [ 28, 0, 0 ] => 1, [ 28, 23, 59 ] => 1, [ 29, 0, 0 ] => 2, [ 30, 23, 59 ] => 3, [ 31, 0, 0 ] => 4 }.each do |(day, hour, minute), count|
      travel_to Time.zone.local(2026, 12, day, hour, minute)
      assert_equal count, released_to(ANA).size, "#{day}, #{hour}:#{minute}"
      assert_equal released_to(ANA), released_to(BETO)
    end

    [ 1, 2, 3, 4 ].each do |day|
      travel_to Time.zone.local(2027, 1, day)
      assert_equal @incident.clues.ids, released_to(ANA)
    end
  end

  test "of a clue that did not come out, tells only the day" do
    clues = investigation_of(ANA, @incident).clues

    assert_equal MONDAY.step(MONDAY + 4).to_a, clues.map(&:released_on)
    assert_equal [ true, true, true, false, false ], clues.map(&:released?)
    clues.last(2).each { assert_equal [ :released_on ], it.to_h.compact.keys }
  end

  test "a clue already opened that did not come out yet is hidden again, until its day" do
    thursday = @incident.clues.fourth
    open_clue(ANA, @first).clue_openings.create!(clue: thursday)

    assert_equal [ :released_on ], investigation_of(ANA, @incident).clues.fourth.to_h.compact.keys

    travel_to Time.zone.local(2026, 12, 31)
    assert_equal "conteúdo 4", investigation_of(ANA, @incident).clues.fourth.body
  end

  test "a clue that did not come out does not exist, and nothing is recorded" do
    thursday = @incident.clues.fourth

    travel_to Time.zone.local(2026, 12, 30, 23, 59)
    assert_raises(ActiveRecord::RecordNotFound) { open_clue(ANA, thursday) }
    assert_nothing_recorded

    travel_to Time.zone.local(2026, 12, 31)
    assert_equal "conteúdo 4", open_clue(ANA, thursday).clues.fourth.body
  end

  # Causas e pistas abertas

  test "lists the causes in order, without saying which one is actual" do
    @actual.update!(position: 9)

    options = investigation_of(ANA, @incident).options

    assert_equal [ "Causa 1", "Causa 3", "Causa 4", "Causa 2" ], options.map(&:description)
    assert_equal %i[ id description ], options.first.to_h.keys
  end

  test "has no result before answering, even after the week" do
    travel_to NEXT_MONDAY.in_time_zone

    assert_nil investigation_of(ANA, @incident).result
    assert_nil open_clue(ANA, @first).result
  end

  test "opening a clue shows only that one, and keeps it open for the same person" do
    assert_equal [ nil, "conteúdo 2", nil ], open_clue(ANA, @second).clues.first(3).map(&:body)

    assert_equal [ nil, "conteúdo 2", nil ], investigation_of(ANA, @incident).clues.first(3).map(&:body)
    assert_equal [ nil, nil, nil ], investigation_of(BETO, @incident).clues.first(3).map(&:body)
  end

  test "opening the same clue again records it once" do
    2.times { open_clue(ANA, @first) }

    assert_equal [ @first.id ], opened_by(ANA)
    assert_equal 1, Practice::Investigation.count
  end

  test "an incident of the future does not exist, whatever the action" do
    travel_to Time.zone.local(2026, 12, 27, 23, 59)

    assert_raises(ActiveRecord::RecordNotFound) { investigation_of(ANA, @incident) }
    assert_raises(ActiveRecord::RecordNotFound) { open_clue(ANA, @first) }
    assert_raises(ActiveRecord::RecordNotFound) { guess(ANA, @incident, @wrong) }
    assert_raises(ActiveRecord::RecordNotFound) { diagnose(ANA, @incident, @wrong) }
    assert_nothing_recorded

    travel_to Time.zone.local(2026, 12, 28)
    assert_equal [ @first.id ], open_clue(ANA, @first).clues.select(&:open?).map(&:id)
  end

  test "an incident or a clue that was never created does not exist" do
    assert_raises(ActiveRecord::RecordNotFound) { Practice::Investigation.of(user_id: ANA, incident_id: 0) }
    assert_raises(ActiveRecord::RecordNotFound) { Practice::Investigation.open_clue(0, user_id: ANA) }
    assert_nothing_recorded
  end

  # Lista

  test "lists the published incidents, newest first, each with where the person is" do
    oldest = create_incident(published_on: MONDAY - 14, title: "Terceiro")
    middle = create_incident(published_on: MONDAY - 7, title: "Segundo")
    create_incident(published_on: MONDAY + 7, title: "Futuro")
    open_clue(ANA, middle.clues.first)
    diagnose(ANA, oldest, oldest.causes.first)
    guess(BETO, @incident, @wrong)

    assert_equal [ [ "Checkout lento", :not_started ], [ "Segundo", :investigating ], [ "Terceiro", :diagnosed ] ],
      Practice::Investigation.of_each_incident(user_id: ANA).map { [ it.title, it.state ] }
    assert_equal %i[ guessed not_started not_started ],
      Practice::Investigation.of_each_incident(user_id: BETO).map(&:state)

    travel_to NEXT_MONDAY.in_time_zone
    assert_equal :diagnosed, investigation_of(BETO, @incident).state
  end

  test "listing records nothing, and has nothing to show before the first incident comes out" do
    Practice::Investigation.of_each_incident(user_id: ANA)
    assert_nothing_recorded

    travel_to Time.zone.local(2026, 12, 27, 23, 59)
    assert_empty Practice::Investigation.of_each_incident(user_id: ANA)
  end

  # Palpite

  test "a guess is recorded without confirmation, also without opening a clue, and tells nothing of the answer" do
    investigation = guess(ANA, @incident, @wrong)

    [ investigation, investigation_of(ANA, @incident) ].each do |seen|
      assert_equal "Causa 1", seen.guessed_cause.description
      assert_equal :guessed, seen.state
      assert_nil seen.result
    end
    assert_equal Time.current, investigation.diagnosed_at
    assert_empty opened_by(ANA)
  end

  test "the guess can change until sunday, and the first one is kept" do
    first_time = Time.current
    guess(ANA, @incident, @wrong)

    travel_to Time.zone.local(2027, 1, 3, 23, 59, 59)
    investigation = guess(ANA, @incident, @actual)

    assert_empty investigation.errors
    assert_equal [ @actual, @wrong, first_time ], investigation.reload.then { [ it.cause, it.first_cause, it.diagnosed_at ] }
  end

  test "guessing the same cause again changes nothing" do
    before = guess(ANA, @incident, @wrong).reload.attributes

    travel 1.hour
    assert_equal before, guess(ANA, @incident, @wrong).reload.attributes
  end

  test "a guess that arrives after the week is not recorded, and the earlier one stands" do
    guess(ANA, @incident, @wrong)

    travel_to NEXT_MONDAY.in_time_zone
    late = guess(ANA, @incident, @actual)
    assert late.diagnosed?
    assert_equal "Causa 1", late.result.chosen_cause.description

    first = guess(BETO, @incident, @actual)
    assert_equal [ "A semana deste incidente acabou. Agora o diagnóstico é definitivo." ], first.errors[:base]
    assert_equal :not_started, first.state
    assert_equal [ ANA ], Practice::Investigation.pluck(:user_id)
  end

  test "a guess without a cause of this incident asks for one and records nothing" do
    assert_asks_for_a_cause { |cause_id| Practice::Investigation.guess(@incident.id, user_id: ANA, cause_id:) }
  end

  test "an invalid guess keeps the one there was" do
    guess(ANA, @incident, @wrong)

    assert_equal [ "Escolha uma causa" ], guess(ANA, @incident, nil).errors[:cause]
    assert_equal "Causa 1", investigation_of(ANA, @incident).guessed_cause.description
  end

  test "until the week ends, nobody has the actual cause, the explanation, the course nor the counts" do
    @incident.update!(course_id: 1)
    (11..16).each { guess(it, @incident, @actual) }

    with_courses([ course(1, published: true) ]) do
      travel_to Time.zone.local(2027, 1, 3, 23, 59, 59)
      assert_equal [ nil, nil ], investigation_of(11, @incident).then { [ it.result, it.related_course ] }

      travel_to NEXT_MONDAY.in_time_zone
      assert investigation_of(11, @incident).then { it.result && it.related_course }
    end
  end

  test "whoever diagnosed before the guess existed waits for monday too" do
    investigation = open_clue(ANA, @first)
    investigation.update_columns(cause_id: @wrong.id, first_cause_id: @wrong.id, diagnosed_at: 1.day.ago)

    assert_nil investigation_of(ANA, @incident).result
    assert_equal [ "conteúdo 1", nil, nil, nil, nil ], investigation_of(ANA, @incident).clues.map(&:body)
    assert_equal @actual, guess(ANA, @incident, @actual).cause
  end

  test "clues opened after the guess count, until the person sees the result" do
    open_clue(ANA, @second)
    guess(ANA, @incident, @wrong)
    open_clue(ANA, @first)

    travel_to NEXT_MONDAY.in_time_zone
    open_clue(ANA, @third)
    investigation_of(ANA, @incident).see_result
    open_clue(ANA, @incident.clues.fourth)

    assert_equal [ @second, @first, @third ].map(&:id), opened_by(ANA)
    assert_equal({ @second.id => 1, @first.id => 2, @third.id => 3 }, investigation_of(ANA, @incident).result.opening_order)
  end

  test "looking at the case during the week, or without an answer, is not seeing the result" do
    guess(ANA, @incident, @wrong).see_result
    assert_nil investigation_of(ANA, @incident).result_seen_at

    travel_to NEXT_MONDAY.in_time_zone
    investigation_of(BETO, @incident).see_result
    assert_equal [ ANA ], Practice::Investigation.pluck(:user_id)

    seen_at = Time.current
    investigation_of(ANA, @incident).see_result
    travel 1.hour
    investigation_of(ANA, @incident).see_result
    assert_equal seen_at, investigation_of(ANA, @incident).result_seen_at
  end

  # Resultado e diagnóstico definitivo

  test "after the week, the result has the actual cause, the explanation, every clue and the last guess" do
    [ @actual, @wrong ].each { guess(ANA, @incident, it) }

    travel_to NEXT_MONDAY.in_time_zone
    seen = investigation_of(ANA, @incident)

    assert_equal "Causa 1", seen.result.chosen_cause.description
    assert_equal "Causa 2", seen.result.actual_cause.description
    assert_equal "Faltou o ANALYZE.", seen.result.explanation
    assert_equal (1..5).map { "conteúdo #{it}" }, seen.clues.map(&:body)
    assert_nil investigation_of(BETO, @incident).result
  end

  test "a diagnosis during the week is refused, and the guess stands" do
    refusal = [ "A semana deste incidente não acabou. Dê um palpite, que dá para trocar até domingo." ]
    travel_to Time.zone.local(2027, 1, 3, 23, 59, 59)

    assert_equal refusal, diagnose(ANA, @incident, @wrong).errors[:base]
    assert_nothing_recorded

    guess(ANA, @incident, @wrong)
    assert_equal refusal, diagnose(ANA, @incident, @actual).errors[:base]
    assert_equal "Causa 1", investigation_of(ANA, @incident).guessed_cause.description
  end

  test "after the week, who did not guess has every clue and a diagnosis with the answer right away" do
    open_clue(ANA, @third)
    travel_to NEXT_MONDAY.in_time_zone
    assert_equal [ nil, nil, "conteúdo 3", nil, nil ], investigation_of(ANA, @incident).clues.map(&:body)
    assert investigation_of(ANA, @incident).clues.all?(&:released?)

    investigation = diagnose(ANA, @incident, @wrong)

    assert_equal [ Time.current ] * 2, investigation.then { [ it.diagnosed_at, it.result_seen_at ] }
    [ investigation, investigation_of(ANA, @incident) ].each do |seen|
      assert_equal "Causa 1", seen.result.chosen_cause.description
      assert_equal "Causa 2", seen.result.actual_cause.description
      assert_equal (1..5).map { "conteúdo #{it}" }, seen.clues.map(&:body)
    end
  end

  test "a diagnosis without a cause of this incident asks for one and records nothing" do
    travel_to NEXT_MONDAY.in_time_zone

    assert_asks_for_a_cause { |cause_id| Practice::Investigation.diagnose(@incident.id, user_id: ANA, cause_id:) }
  end

  test "the choice to confirm is one of the causes of this incident" do
    investigation = investigation_of(ANA, @incident)

    assert_equal "Causa 1", investigation.choose(@wrong.id.to_s).description
    assert_empty investigation.errors
    assert_nil investigation.choose("0")
    assert_equal [ "Escolha uma causa" ], investigation.errors[:cause]
  end

  test "a second diagnosis keeps the first, even with a cause that does not exist" do
    travel_to NEXT_MONDAY.in_time_zone
    first_time = Time.current
    diagnose(ANA, @incident, @wrong)

    travel 1.hour
    [ @actual, nil ].each do |cause|
      investigation = diagnose(ANA, @incident, cause)

      assert_empty investigation.errors
      assert_equal "Causa 1", investigation.result.chosen_cause.description
      assert_equal first_time, investigation.diagnosed_at
    end
  end

  test "a diagnosis after the week does not replace the guess" do
    guess(ANA, @incident, @wrong)
    travel_to NEXT_MONDAY.in_time_zone

    assert_equal "Causa 1", diagnose(ANA, @incident, @actual).result.chosen_cause.description
  end

  test "a clue opened after the diagnosis is shown and not recorded" do
    travel_to NEXT_MONDAY.in_time_zone
    open_clue(ANA, @first)
    diagnose(ANA, @incident, @wrong)

    assert_equal "conteúdo 2", open_clue(ANA, @second).clues.second.body
    assert_equal [ @first.id ], opened_by(ANA)
  end

  # Comparação

  test "counts the causes and the clues over everyone who answered, the person included" do
    (11..12).each { guess(it, @incident, @wrong) }
    (13..16).each { guess(it, @incident, @actual) }
    open_clue(ANA, @first)
    travel_to NEXT_MONDAY.in_time_zone
    diagnose(17, @incident, @actual)
    diagnose(ANA, @incident, @wrong)

    comparison = investigation_of(ANA, @incident).result.comparison

    assert_equal 8, comparison.total
    assert_equal [ 3, 5, 0, 0 ], comparison.choices.values_at(*@incident.causes.ids)
    assert_equal [ 1, 0, 0, 0, 0 ], comparison.openings.values_at(*@incident.clues.ids)
  end

  test "whoever opened clues without answering, or answered another incident, is in no count" do
    other = create_incident(published_on: MONDAY - 7)
    diagnose(30, other, other.causes.first)
    open_clue(BETO, @first)
    open_clue(20, @second)
    (20..23).each { guess(it, @incident, @actual) }
    guess(ANA, @incident, @wrong)

    travel_to NEXT_MONDAY.in_time_zone
    comparison = investigation_of(ANA, @incident).result.comparison

    assert_equal 5, comparison.total
    assert_equal [ 1, 4, 0, 0 ], comparison.choices.values_at(*@incident.causes.ids)
    assert_equal [ 0, 1, 0, 0, 0 ], comparison.openings.values_at(*@incident.clues.ids)
  end

  test "with less than 5 people there are no counts" do
    (11..13).each { guess(it, @incident, @wrong) }
    guess(ANA, @incident, @wrong)
    travel_to NEXT_MONDAY.in_time_zone
    assert_equal [ nil, nil ], investigation_of(ANA, @incident).result.then { [ it.comparison, it.mind_changes ] }

    diagnose(BETO, @incident, @wrong)
    result = investigation_of(ANA, @incident).result
    assert_equal 5, result.comparison.total
    assert_nil result.mind_changes, "só 4 deram palpite na semana"
  end

  test "counts who ended the week with another guess, and not who came back to the first" do
    (11..18).each { guess(it, @incident, @wrong) }
    (11..13).each { guess(it, @incident, @actual) }
    [ @actual, @wrong ].each { guess(14, @incident, it) }

    travel_to NEXT_MONDAY.in_time_zone
    diagnose(ANA, @incident, @actual)

    assert_equal [ 8, 3 ], investigation_of(ANA, @incident).result.mind_changes.then { [ it.total, it.changed ] }
    assert_equal 9, investigation_of(ANA, @incident).result.comparison.total
  end

  test "the result says nothing about who the others are" do
    (987_654..987_658).each { guess(it, @incident, @actual) }
    travel_to NEXT_MONDAY.in_time_zone

    result = diagnose(ANA, @incident, @wrong).result

    assert_equal %i[ total choices openings ], result.comparison.to_h.keys
    assert_equal %i[ total changed ], result.mind_changes.to_h.keys
    assert_no_match(/98765/, result.inspect)
  end

  test "keeps the order in which the person opened the clues" do
    open_clue(BETO, @second)
    [ @third, @first ].each { open_clue(ANA, it) }
    travel_to NEXT_MONDAY.in_time_zone

    assert_equal({ @third.id => 1, @first.id => 2 }, diagnose(ANA, @incident, @wrong).result.opening_order)
    assert_empty diagnose(20, @incident, @wrong).result.opening_order
  end

  test "points to the related course only with the result and only if it is published" do
    courses = [ course(1, published: true), course(2, published: false) ]
    @incident.update!(course_id: 1)
    travel_to NEXT_MONDAY.in_time_zone

    with_courses(courses) do
      assert_nil investigation_of(ANA, @incident).related_course
      diagnose(ANA, @incident, @wrong)
      assert_equal courses.first, investigation_of(ANA, @incident).related_course

      [ 2, 0, nil ].each do |course_id|
        @incident.update!(course_id:)
        assert_nil investigation_of(ANA, @incident).related_course, course_id.inspect
      end
    end
  end

  # Banco

  test "the database refuses a second investigation, a second opening and half a diagnosis" do
    investigation = open_clue(ANA, @first)

    assert_refused_by_database(ActiveRecord::RecordNotUnique) do
      Practice::Investigation.insert!({ user_id: ANA, incident_id: @incident.id })
    end
    assert_refused_by_database(ActiveRecord::RecordNotUnique) do
      Practice::ClueOpening.insert!({ investigation_id: investigation.id, clue_id: @first.id })
    end
    assert_refused_by_database(ActiveRecord::CheckViolation) { investigation.update_column(:cause_id, @wrong.id) }
    assert_refused_by_database(ActiveRecord::CheckViolation) { investigation.update_column(:diagnosed_at, Time.current) }
    assert_refused_by_database(ActiveRecord::CheckViolation) do
      investigation.update_columns(cause_id: @wrong.id, diagnosed_at: Time.current)
    end
  end

  private
    def course(id, published:) = Learning::CourseSummary.new(id:, title: "Curso", published:)

    # Os cursos são de outro módulo: aqui basta o que a API pública dele responderia.
    def with_courses(courses)
      original = Learning.method(:courses)
      Learning.define_singleton_method(:courses) { |ids| courses.select { it.id.in?(ids) } }
      yield
    ensure
      Learning.define_singleton_method(:courses, original)
    end

    def assert_asks_for_a_cause
      foreign = create_incident(published_on: MONDAY - 7).causes.first

      [ nil, "", "abc", "#{@wrong.id}abc", [ @wrong.id, foreign.id ], foreign.id ].each do |cause_id|
        investigation = yield(cause_id)

        assert_not investigation.answered?, cause_id.inspect
        assert_equal [ "Escolha uma causa" ], investigation.errors[:cause]
        assert_nil investigation.result
      end
      assert_nothing_recorded
    end

    def released_to(user_id) = investigation_of(user_id, @incident).clues.select(&:released?).map(&:id)

    def opened_by(user_id)
      Practice::ClueOpening.joins(:investigation).where(practice_investigations: { user_id: }).pluck(:clue_id)
    end

    def assert_nothing_recorded
      assert_equal 0, Practice::Investigation.count
      assert_equal 0, Practice::ClueOpening.count
    end

    # Com um ponto de retorno: depois de um erro, o PostgreSQL recusa o resto da transação do teste.
    def assert_refused_by_database(error, &block)
      assert_raises(error) { ApplicationRecord.transaction(requires_new: true, &block) }
    end
end
