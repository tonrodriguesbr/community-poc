require "test_helper"
require_relative "../../conversation_factory"

# O que o mapa do Início conta e lista em Community.
class Community::ActivityLogTest < ActiveSupport::TestCase
  include ConversationFactory
  include CoursesTestHelper

  CAIO = 3
  COURSE, LESSON = 1, 7
  MONDAY = Date.new(2026, 12, 28)
  TUESDAY = MONDAY + 1
  WEEK = MONDAY..(MONDAY + 6)

  setup do
    travel_to at(MONDAY, 10)
    add_course COURSE, members: [ ANA, BETO ], lessons: { LESSON => true }
  end

  test "counts a conversation and a lesson question in the day they were opened, in São Paulo" do
    general = travel_to(at(MONDAY, 23, 59)) { publish(body: "Uma **dúvida**") }
    in_lesson = travel_to(at(TUESDAY, 0, 1)) { ask }

    assert_equal({ MONDAY => 1, TUESDAY => 1 }, counts)
    assert_equal [ Community::Activity.new(kind: :asked_question, question_id: general.id, excerpt: "Uma dúvida") ], list(MONDAY)
    assert_equal [ in_lesson.id ], list(TUESDAY).map(&:question_id)
  end

  test "several answers in the same conversation count once a day" do
    question = publish(user_id: BETO, body: "A pergunta")
    3.times { reply(question, user_id: ANA, body: "Resposta #{it}") }
    travel_to(at(TUESDAY, 10)) { reply(question, user_id: ANA, body: "Mais uma") }

    assert_equal({ MONDAY => 1, TUESDAY => 1 }, counts)
    [ MONDAY, TUESDAY ].each do |day|
      assert_equal [ Community::Activity.new(kind: :answered_question, question_id: question.id, excerpt: "A pergunta") ], list(day)
    end
  end

  test "answers in different conversations count one each" do
    2.times { reply(publish(user_id: BETO, body: "Pergunta #{it}"), user_id: ANA) }

    assert_equal({ MONDAY => 2 }, counts)
    assert_equal 2, list(MONDAY).size
  end

  test "answering one's own conversation does not count" do
    question = publish
    travel_to(at(TUESDAY, 10)) { reply(question, user_id: ANA) }

    assert_equal({ MONDAY => 1 }, counts)
    assert_equal [ :asked_question ], list(MONDAY).map(&:kind)
    assert_empty list(TUESDAY)
  end

  test "editing a text or accepting an answer does not count" do
    mine, others = publish, publish(user_id: BETO, body: "De Beto")
    answer = reply(mine)
    own_answer = reply(others, user_id: ANA)

    travel_to at(TUESDAY, 10) do
      mine.edit(user_id: ANA, body: "Outro texto")
      own_answer.edit(user_id: ANA, body: "Outra resposta")
      mine.accept(answer.id, user_id: ANA)
    end

    assert_equal({ MONDAY => 2 }, counts)
    assert_empty list(TUESDAY)
  end

  test "what was deleted is gone, also the answers of others in it" do
    question = publish(user_id: BETO)
    answer = reply(question, user_id: ANA)
    answer.remove(user_id: ANA)
    assert_equal [ {}, [] ], [ counts, list(MONDAY) ]

    reply(question, user_id: ANA)
    assert_equal({ MONDAY => 1 }, counts)
    question.remove(user_id: BETO)
    assert_equal [ {}, [] ], [ counts, list(MONDAY) ]
  end

  test "deleting one of two answers in the day keeps the conversation" do
    question = publish(user_id: BETO)
    first, = 2.times.map { reply(question, user_id: ANA, body: "Resposta #{it}") }
    first.remove(user_id: ANA)

    assert_equal({ MONDAY => 1 }, counts)
  end

  test "leaves out the lesson questions and answers of a course the person cannot open anymore" do
    ask(body: "De Ana")
    reply(ask(user_id: BETO, body: "De Beto"), user_id: ANA)
    general = publish
    assert_equal({ MONDAY => 3 }, counts)

    @courses[COURSE].members.delete(ANA)

    assert_equal({ MONDAY => 1 }, counts)
    assert_equal [ general.id ], list(MONDAY).map(&:question_id)
  end

  # O admin abre todos os cursos, mas não está em Learning.course_ids_of.
  test "counts in a course the person can open without being in it" do
    question = ask(user_id: BETO)
    question.answers.create!(user_id: CAIO, body: "Assim.")
    Learning.define_singleton_method(:course_accessible?) { |user_id:, course_id:| user_id == CAIO }

    assert_equal({ MONDAY => 1 }, counts(CAIO))
    assert_equal [ question.id ], list(MONDAY, user_id: CAIO).map(&:question_id)
  end

  test "each person has only their own, exactly as counted" do
    question = publish
    reply(question)
    publish(user_id: BETO, body: "Outra")

    assert_equal [ { MONDAY => 1 }, { MONDAY => 2 }, {} ], [ ANA, BETO, CAIO ].map { counts(it) }
    assert_equal [ %i[ asked_question ], %i[ answered_question asked_question ], [] ],
      [ ANA, BETO, CAIO ].map { |id| list(MONDAY, user_id: id).map(&:kind) }
  end

  private
    def at(day, hour, minute = 0) = day.in_time_zone.change(hour:, min: minute)

    def counts(user_id = ANA) = Community.activity_counts(user_id:, days: WEEK)

    def list(day, user_id: ANA) = Community.activities(user_id:, day:)
end
