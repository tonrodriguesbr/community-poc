require "test_helper"
require "action_cable/test_helper"
require_relative "../../conversation_factory"

class Community::AcceptanceTest < ActiveSupport::TestCase
  include ConversationFactory
  include ActionCable::TestHelper

  setup do
    @question = publish(user_id: ANA)
    @first = reply(@question, body: "Primeira")
    @own = reply(@question, user_id: ANA, body: "Resolvi assim")
  end

  test "whoever started the conversation accepts an answer, their own included" do
    assert_not @question.solved?

    [ @first, @own ].each do |answer|
      @question.accept(answer.id.to_s, user_id: ANA)

      assert_equal answer, @question.reload.accepted_answer
      assert @question.solved?
    end
  end

  test "accepting changes neither the order of the answers nor of the list" do
    other = publish(body: "Mais nova")
    @question.accept(@own.id, user_id: ANA)

    assert_equal [ @first, @own ], @question.reload.answers.to_a
    assert_equal [ other, @question ], Community::Question.by_activity.to_a
  end

  test "undoing leaves the conversation without an accepted answer, and twice is not an error" do
    @question.accept(@first.id, user_id: ANA)

    2.times { @question.undo_acceptance(user_id: ANA) }
    assert_nil @question.reload.accepted_answer
  end

  test "accepting the one already accepted changes nothing" do
    2.times { @question.accept(@first.id, user_id: ANA) }

    assert_equal @first, @question.reload.accepted_answer
  end

  test "nobody else accepts or undoes, whoever wrote the answer included" do
    assert_raises(Community::NotAuthor) { @question.accept(@first.id, user_id: BETO) }
    assert_nil @question.reload.accepted_answer

    @question.accept(@own.id, user_id: ANA)
    [ BETO, nil ].each do |user_id|
      assert_raises(Community::NotAuthor) { @question.accept(@first.id, user_id:) }
      assert_raises(Community::NotAuthor) { @question.undo_acceptance(user_id:) }
    end
    assert_equal @own, @question.reload.accepted_answer
  end

  test "an answer of another conversation, or that does not exist, is not found and changes nothing" do
    @question.accept(@first.id, user_id: ANA)
    foreign = reply(publish(user_id: ANA, body: "Outra"))

    [ foreign.id, 0, nil, "abc" ].each do |answer_id|
      assert_raises(ActiveRecord::RecordNotFound) { @question.accept(answer_id, user_id: ANA) }
      assert_equal @first, @question.reload.accepted_answer
    end
  end

  test "removing the accepted answer keeps the conversation, without an accepted one" do
    { "destroy" => @first, "delete" => @own }.each do |how, answer|
      @question.accept(answer.id, user_id: ANA)
      answer.public_send(how)

      assert_nil @question.reload.accepted_answer_id, how
    end
  end

  test "removing a conversation takes its answers, accepted or not, and no other" do
    kept = reply(publish(body: "Outra"))
    @question.accept(@first.id, user_id: ANA)
    @question.destroy

    assert_equal [ kept ], Community::Answer.all.to_a
  end

  test "signals who has the conversation open when something changes" do
    stream = Turbo::StreamsChannel.send(:stream_name_from, @question)

    assert_broadcasts(stream, 2) do
      2.times { @question.accept(@first.id, user_id: ANA) }
      2.times { @question.undo_acceptance(user_id: ANA) }
    end
  end
end
