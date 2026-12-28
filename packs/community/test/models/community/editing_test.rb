require "test_helper"
require "action_cable/test_helper"
require_relative "../../conversation_factory"

class Community::EditingTest < ActiveSupport::TestCase
  include ConversationFactory
  include ActionCable::TestHelper

  setup do
    @question = publish(user_id: ANA, topic: "rails", body: "Como faz?")
    @answer = reply(@question, user_id: BETO, body: "Assim.")
  end

  test "the author changes the text and the topic, and the mark appears" do
    assert_not @question.edited?

    assert @question.edit(user_id: ANA, topic: "jobs", body: "Como vocês fazem?")
    assert @answer.edit(user_id: BETO, body: "Assim, melhor.")
    assert_equal [ "jobs", "Como vocês fazem?" ], @question.reload.then { [ it.topic, it.body ] }
    assert_equal "Assim, melhor.", @answer.reload.body
    assert @question.edited?
    assert @answer.edited?
  end

  test "saving without changing anything leaves no mark and signals nobody" do
    assert_no_broadcasts(stream) do
      assert @question.edit(user_id: ANA, topic: "rails", body: "\r\nComo faz?  ")
      assert @answer.edit(user_id: BETO, body: "Assim.\r\n")
    end
    assert_not @question.reload.edited?
    assert_not @answer.reload.edited?
  end

  test "a change signals who has the conversation open" do
    assert_broadcasts(stream, 2) do
      @question.edit(user_id: ANA, topic: "rails", body: "Outro")
      @answer.edit(user_id: BETO, body: "Outra")
    end
  end

  test "changing the topic moves the conversation to the other filter, in the same place of the list" do
    newest = travel(1.hour) { publish(topic: "jobs", body: "Mais nova") }
    travel(2.hours) { @question.edit(user_id: ANA, topic: "jobs", body: "Como faz?") }

    assert_equal [ newest, @question ], Community::QuestionList.new(topic: "jobs").questions
    assert_empty Community::QuestionList.new(topic: "rails").questions
  end

  test "an accepted answer stays accepted after being edited" do
    @question.accept(@answer.id, user_id: ANA)
    @answer.edit(user_id: BETO, body: "Assim, melhor.")

    assert_equal @answer, @question.reload.accepted_answer
  end

  test "a text that cannot be published is refused, kept to be fixed, and changes nothing" do
    { "" => "O texto não pode ficar em branco", nil => "O texto não pode ficar em branco",
      "a" * 5_001 => "O texto precisa ter no máximo 5000 caracteres" }.each do |body, error|
      [ @question, @answer ].each do |message|
        assert_not message.edit(user_id: message.user_id, body:)
        assert_equal error, message.body_error
        assert_equal body.to_s, message.body.to_s
        assert_not message.reload.edited?
      end
    end
    assert_not @question.edit(user_id: ANA, topic: "cobol", body: "Como faz?")
    assert_equal [ "Escolha um assunto" ], @question.errors[:topic]
    assert_equal [ "rails", "Como faz?" ], @question.reload.then { [ it.topic, it.body ] }
  end

  test "a text the person already published in the same place is refused" do
    publish(user_id: ANA, topic: "jobs", body: "Repetido")
    reply(@question, user_id: BETO, body: "Repetida")

    assert_not @question.edit(user_id: ANA, topic: "jobs", body: "Repetido")
    assert_not @answer.edit(user_id: BETO, body: "Repetida")
    assert_equal [ "Você já publicou este texto" ] * 2, [ @question.body_error, @answer.body_error ]
    assert_equal [ "Repetido", "Repetida" ], [ @question.body, @answer.body ]
    assert_equal [ "Como faz?", "Assim." ], [ @question.reload.body, @answer.reload.body ]

    assert @question.edit(user_id: ANA, topic: "rails", body: "Repetido"), "in another topic it is allowed"
  end

  test "nobody else edits, not even whoever started the conversation" do
    assert_raises(Community::NotAuthor) { @answer.edit(user_id: ANA, body: "Trocado") }
    [ BETO, nil ].each do |user_id|
      assert_raises(Community::NotAuthor) { @question.edit(user_id:, topic: "rails", body: "Trocado") }
    end
    assert_equal [ "Como faz?", "Assim." ], [ @question.reload.body, @answer.reload.body ]
  end

  private
    def stream = Turbo::StreamsChannel.send(:stream_name_from, @question)
end
