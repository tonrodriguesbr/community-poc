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

  # Antes do diagnóstico

  test "looking at an incident records nothing" do
    investigation = investigation_of(ANA, @incident)
    investigation.clues
    investigation.options
    investigation.choose(@wrong.id)

    assert_nothing_recorded
  end

  test "shows the closed clues in order, without their content" do
    @incident.clues.create!(kind: "code", title: "Primeira", body: "segredo", position: 0)

    clues = investigation_of(ANA, @incident).clues

    assert_equal [ "Primeira", "Pista 1", "Pista 2", "Pista 3" ], clues.map(&:title)
    assert_equal %w[ code log log log ], clues.map(&:kind)
    assert_equal [ nil ], clues.map(&:body).uniq
    assert clues.none?(&:open?)
  end

  test "lists the causes in order, without saying which one is actual" do
    @actual.update!(position: 9)

    options = investigation_of(ANA, @incident).options

    assert_equal [ "Causa 1", "Causa 3", "Causa 4", "Causa 2" ], options.map(&:description)
    assert_equal %i[ id description ], options.first.to_h.keys
  end

  test "has no result before the diagnosis" do
    assert_nil investigation_of(ANA, @incident).result
    assert_nil open_clue(ANA, @first).result
  end

  test "opening a clue shows only that one, and keeps it open for the same person" do
    assert_equal [ nil, "conteúdo 2", nil ], open_clue(ANA, @second).clues.map(&:body)

    assert_equal [ nil, "conteúdo 2", nil ], investigation_of(ANA, @incident).clues.map(&:body)
    assert_equal [ nil, nil, nil ], investigation_of(BETO, @incident).clues.map(&:body)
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
    diagnose(BETO, @incident, @wrong)

    assert_equal [ [ "Checkout lento", :not_started ], [ "Segundo", :investigating ], [ "Terceiro", :diagnosed ] ],
      Practice::Investigation.of_each_incident(user_id: ANA).map { [ it.title, it.state ] }
    assert_equal %i[ diagnosed not_started not_started ],
      Practice::Investigation.of_each_incident(user_id: BETO).map(&:state)
  end

  test "listing records nothing, and has nothing to show before the first incident comes out" do
    Practice::Investigation.of_each_incident(user_id: ANA)
    assert_nothing_recorded

    travel_to Time.zone.local(2026, 12, 27, 23, 59)
    assert_empty Practice::Investigation.of_each_incident(user_id: ANA)
  end

  # Diagnóstico

  test "without a cause of this incident, asks for one and records nothing" do
    foreign = create_incident(published_on: MONDAY - 7).causes.first

    [ nil, "", "abc", "#{@wrong.id}abc", [ @wrong.id, foreign.id ], foreign.id ].each do |cause_id|
      investigation = Practice::Investigation.diagnose(@incident.id, user_id: ANA, cause_id:)

      assert_not investigation.diagnosed?, cause_id.inspect
      assert_equal [ "Escolha uma causa" ], investigation.errors[:cause]
      assert_nil investigation.result
    end
    assert_nothing_recorded
  end

  test "the choice to confirm is one of the causes of this incident" do
    investigation = investigation_of(ANA, @incident)

    assert_equal "Causa 1", investigation.choose(@wrong.id.to_s).description
    assert_empty investigation.errors
    assert_nil investigation.choose("0")
    assert_equal [ "Escolha uma causa" ], investigation.errors[:cause]
  end

  test "the diagnosis reveals the actual cause, the explanation and every clue" do
    open_clue(ANA, @third)
    investigation = diagnose(ANA, @incident, @wrong)

    assert_equal Time.current, investigation.diagnosed_at
    [ investigation, investigation_of(ANA, @incident) ].each do |seen|
      assert_equal "Causa 1", seen.result.chosen_cause.description
      assert_equal "Causa 2", seen.result.actual_cause.description
      assert_equal "Faltou o ANALYZE.", seen.result.explanation
      assert_equal [ "conteúdo 1", "conteúdo 2", "conteúdo 3" ], seen.clues.map(&:body)
    end
    assert_nil investigation_of(BETO, @incident).result
  end

  test "can be diagnosed without opening a clue" do
    assert_equal "Causa 2", diagnose(ANA, @incident, @actual).result.chosen_cause.description
    assert_empty opened_by(ANA)
  end

  test "a second diagnosis keeps the first, even with a cause that does not exist" do
    first_time = Time.current
    diagnose(ANA, @incident, @wrong)

    travel 1.hour
    [ @actual, nil ].each do |cause|
      investigation = diagnose(ANA, @incident, cause)

      assert investigation.diagnosed?
      assert_equal "Causa 1", investigation.result.chosen_cause.description
      assert_equal first_time, investigation.diagnosed_at
    end
  end

  test "a clue opened after the diagnosis is shown and not recorded" do
    open_clue(ANA, @first)
    diagnose(ANA, @incident, @wrong)

    assert_equal "conteúdo 2", open_clue(ANA, @second).clues.second.body
    assert_equal [ @first.id ], opened_by(ANA)
  end

  # Comparação

  test "counts the choices and the clues opened over everyone who finished, the person included" do
    others = (11..17).to_a
    others.first(2).each { diagnose(it, @incident, @wrong) }
    others.last(5).each { diagnose(it, @incident, @actual) }
    open_clue(ANA, @first)
    diagnose(ANA, @incident, @wrong)

    comparison = investigation_of(ANA, @incident).result.comparison

    assert_equal 8, comparison.total
    assert_equal [ 3, 5, 0, 0 ], comparison.choices.values_at(*@incident.causes.ids)
    assert_equal [ 1, 0, 0 ], comparison.openings.values_at(*@incident.clues.ids)
  end

  test "whoever opened clues without finishing, or finished another incident, is in no count" do
    other = create_incident(published_on: MONDAY - 7)
    diagnose(30, other, other.causes.first)
    open_clue(BETO, @first)
    open_clue(20, @second)
    diagnose(20, @incident, @actual)
    diagnose(ANA, @incident, @wrong)

    comparison = investigation_of(ANA, @incident).result.comparison

    assert_equal 2, comparison.total
    assert_equal [ 1, 1, 0, 0 ], comparison.choices.values_at(*@incident.causes.ids)
    assert_equal [ 0, 1, 0 ], comparison.openings.values_at(*@incident.clues.ids)
  end

  test "the first person to finish has nobody to compare with" do
    open_clue(BETO, @first)
    diagnose(ANA, @incident, @wrong)
    assert_nil investigation_of(ANA, @incident).result.comparison

    diagnose(BETO, @incident, @wrong)
    assert_equal 2, investigation_of(ANA, @incident).result.comparison.total
  end

  test "the result says nothing about who the others are" do
    diagnose(987_654, @incident, @actual)

    result = diagnose(ANA, @incident, @wrong).result

    assert_equal %i[ total choices openings ], result.comparison.to_h.keys
    assert_no_match(/987654/, result.inspect)
  end

  test "keeps the order in which the person opened the clues" do
    open_clue(BETO, @second)
    [ @third, @first ].each { open_clue(ANA, it) }

    assert_equal({ @third.id => 1, @first.id => 2 }, diagnose(ANA, @incident, @wrong).result.opening_order)
    assert_empty diagnose(20, @incident, @wrong).result.opening_order
  end

  test "points to the related course only after the diagnosis and only if it is published" do
    courses = [ course(1, published: true), course(2, published: false) ]
    @incident.update!(course_id: 1)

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
