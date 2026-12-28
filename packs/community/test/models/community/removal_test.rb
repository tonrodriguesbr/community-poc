require "test_helper"
require "action_cable/test_helper"
require_relative "../../conversation_factory"

class Community::RemovalTest < ActiveSupport::TestCase
  include ConversationFactory
  include ActionCable::TestHelper

  setup do
    @question = publish(user_id: ANA)
    @answer = reply(@question, user_id: BETO)
  end

  test "the author of a conversation removes it with every answer, and nothing else" do
    kept = publish(user_id: ANA, body: "Outra")
    kept_answer = reply(kept, user_id: BETO)
    reply(@question, user_id: ANA, body: "Minha")
    @question.accept(@answer.id, user_id: ANA)

    @question.remove(user_id: ANA)
    assert_equal [ kept ], Community::Question.all.to_a
    assert_equal [ kept_answer ], Community::Answer.all.to_a
    assert_equal [ kept ], Community::QuestionList.new.questions
  end

  test "a removed text can be published again" do
    @question.remove(user_id: ANA)

    assert_not_equal @question.id, publish(user_id: ANA).id
  end

  test "the author of an answer removes only it" do
    other = reply(@question, user_id: BETO, body: "Outra")
    @answer.remove(user_id: BETO)

    assert_equal [ other ], @question.reload.answers.to_a
  end

  test "removing the newest answer takes the conversation back to its previous place" do
    newest = travel(1.hour) { publish(body: "Mais nova") }
    last = travel(2.hours) { reply(@question, body: "Última") }
    assert_equal [ @question, newest ], Community::QuestionList.new.questions

    last.remove(user_id: BETO)
    assert_equal [ newest, @question ], Community::QuestionList.new.questions
  end

  test "removing the accepted answer leaves the conversation without one, and the only answer, without any" do
    @question.accept(@answer.id, user_id: ANA)
    @answer.remove(user_id: BETO)

    assert_not @question.reload.solved?
    assert_equal [ @question ], Community::QuestionList.new(unanswered: "1").questions
  end

  test "removing signals who has the conversation open" do
    stream = Turbo::StreamsChannel.send(:stream_name_from, @question)

    assert_broadcasts(stream, 1) { @answer.remove(user_id: BETO) }
    assert_broadcasts(stream, 1) { @question.remove(user_id: ANA) }
  end

  test "nobody else removes, not even whoever started the conversation" do
    assert_raises(Community::NotAuthor) { @answer.remove(user_id: ANA) }
    [ BETO, nil ].each { |user_id| assert_raises(Community::NotAuthor) { @question.remove(user_id:) } }

    assert_equal [ 1, 1 ], [ Community::Question.count, Community::Answer.count ]
  end

  test "whoever comes after the removal finds nothing" do
    late = Community::Question.find(@question.id)
    late_answer = Community::Answer.find(@answer.id)
    @question.remove(user_id: ANA)

    [ -> { late.remove(user_id: ANA) }, -> { late.edit(user_id: ANA, body: "Tarde") }, -> { late.accept(@answer.id, user_id: ANA) },
      -> { reply(late, body: "Tarde") }, -> { late_answer.edit(user_id: BETO, body: "Tarde") }, -> { late_answer.remove(user_id: BETO) }
    ].each { |action| assert_raises(ActiveRecord::RecordNotFound, &action) }
    assert_equal 0, Community::Answer.count
  end
end
