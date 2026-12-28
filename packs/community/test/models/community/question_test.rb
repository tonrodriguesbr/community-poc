require "test_helper"
require_relative "../../conversation_factory"

class Community::QuestionTest < ActiveSupport::TestCase
  include ConversationFactory

  setup { travel_to Time.zone.local(2026, 12, 28, 10) }

  # Publicar

  test "publishes with a topic and a text" do
    question = publish(topic: "jobs", body: "A fila parou.")

    assert question.persisted?
    assert_equal [ ANA, "jobs", "A fila parou." ], question.reload.then { [ it.user_id, it.topic, it.body ] }
    assert_equal "Filas e jobs", question.topic_name
    assert_nil question.edited_at
  end

  test "the same person publishing the same text in the same topic gets the one that exists" do
    first = publish(body: "Mesmo texto")

    assert_equal first, publish(body: "\n  \nMesmo texto  \r\n")
    assert_equal 1, Community::Question.count
  end

  test "the same text in another topic or from another person is a new conversation" do
    questions = [ publish, publish(topic: "jobs"), publish(user_id: BETO), publish(body: "Outro") ]

    assert questions.all?(&:persisted?)
    assert_equal 4, questions.uniq.size
  end

  test "without a topic of the list, asks for one and records nothing" do
    [ nil, "", "cobol", "Rails" ].each do |topic|
      question = publish(topic:)

      assert_not question.persisted?, topic.inspect
      assert_equal [ "Escolha um assunto" ], question.errors[:topic]
      assert_equal "Como vocês fazem?", question.body
    end
    assert_equal 0, Community::Question.count
  end

  test "without a text, refuses and records nothing" do
    [ nil, "", "  \r\n \t ", "\u00a0" ].each do |body|
      assert_equal [ "O texto não pode ficar em branco" ], publish(body:).errors.full_messages, body.inspect
    end
    assert_equal 0, Community::Question.count
  end

  test "takes 5,000 characters, counting each line break as one, and refuses 5,001" do
    longest = "#{"a\r\n" * 2_499}bb"
    assert_equal 5_000, publish(body: longest).reload.body.length

    question = publish(body: "a" * 5_001)
    assert_not question.persisted?
    assert_equal [ "O texto precisa ter no máximo 5000 caracteres" ], question.errors.full_messages
    assert_equal 5_001, question.body.length
  end

  test "drops the blank lines of the start and the spaces of the end, but keeps the indentation" do
    assert_equal "    def a\n\n    end", publish(body: "\r\n \t\r\n    def a\r\n\r\n    end \r\n\r\n").body
    assert_equal "a\nb", publish(body: "a\rb\0").body
  end

  # Lista

  test "lists by the latest activity, which is the last answer or the start of the conversation" do
    old = at(9) { publish(body: "antiga") }
    middle = at(10) { publish(body: "do meio") }
    newest = at(11) { publish(body: "nova") }
    assert_equal [ newest, middle, old ], listed

    at(12) { answer(middle) }
    at(13) { answer(old, user_id: ANA) }
    assert_equal [ old, middle, newest ], listed
    assert_equal [ 13, 12, 11 ], listed.map { it.last_activity_at.hour }
    assert_equal [ 1, 1, 0 ], listed.map(&:answers_count)
  end

  test "an answer older than another does not count as the latest" do
    question = at(9) { publish }
    other = at(11) { publish(body: "outra") }
    at(12) { answer(question, body: "segunda") }
    at(10) { answer(question, body: "primeira") }

    assert_equal [ question, other ], listed
    assert_equal [ 2, 12 ], listed.first.then { [ it.answers_count, it.last_activity_at.hour ] }
  end

  test "at the same instant, the one with the highest id comes first" do
    questions = %w[ a b c ].map { publish(body: it) }
    assert_equal questions.reverse, listed

    questions.first(2).each { answer(it, created_at: 1.minute.from_now) }
    assert_equal questions.values_at(1, 0, 2), listed
  end

  test "editing does not move a conversation" do
    old = at(9) { publish(body: "antiga") }
    newest = at(10) { publish(body: "nova") }
    at(11) { old.update!(body: "antiga, corrigida") }

    assert_equal [ newest, old ], listed
  end

  # Banco

  test "the database refuses the same conversation and the same answer twice" do
    question = publish
    answer(question)

    assert_raises(ActiveRecord::RecordNotUnique) do
      Community::Question.transaction(requires_new: true) { Community::Question.insert!(question.slice(:user_id, :topic, :body)) }
    end
    assert_raises(ActiveRecord::RecordNotUnique) { answer(question) }
  end

  private
    def listed = Community::Question.by_activity.to_a

    def at(hour, &) = travel_to(Time.zone.local(2026, 12, 28, hour), &)
end
