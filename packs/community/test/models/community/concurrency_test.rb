require "test_helper"
require_relative "../../conversation_factory"

# Dois envios ao mesmo tempo, cada um na sua conexão. Sem a transação que envolve os outros testes,
# porque uma conexão não vê o que a outra ainda não confirmou.
class Community::ConcurrencyTest < ActiveSupport::TestCase
  include ConversationFactory

  include CoursesTestHelper

  self.use_transactional_tests = false

  teardown { Community::Question.delete_all }

  test "publishing the same conversation twice at once creates one, and both get it" do
    first, second = while_uncommitted(-> { publish }) { publish }

    assert_equal first, second
    assert_equal 1, Community::Question.count
  end

  test "asking the same twice at once, with a minute or without one, creates one, and both get it" do
    add_course 1, members: [ ANA ], lessons: { 7 => true }

    [ nil, "754" ].each.with_index(1) do |video_second, count|
      first, second = while_uncommitted(-> { ask(video_second:) }) { ask(video_second:) }

      assert_equal first, second
      assert_equal count, Community::Question.count
    end
  end

  test "publishing the same answer twice at once creates one, and both get it" do
    question = publish
    first, second = while_uncommitted(-> { reply(question) }) { reply(question) }

    assert_equal first, second
    assert_equal 1, Community::Answer.count
  end

  test "accepting an answer while it is being removed leaves the conversation without an accepted one" do
    question = publish
    removed = reply(question)

    _, error = while_uncommitted(-> { removed.destroy }) do
      assert_raises(ActiveRecord::RecordNotFound) { question.accept(removed.id, user_id: ANA) }
    end

    assert_kind_of ActiveRecord::RecordNotFound, error
    assert_nil question.reload.accepted_answer_id
  end

  test "removing an answer while it is being accepted leaves the conversation without an accepted one" do
    question = publish
    removed = reply(question)

    while_uncommitted(-> { question.accept(removed.id, user_id: ANA) }) { Community::Answer.find(removed.id).destroy }

    assert_nil question.reload.accepted_answer_id
    assert_equal 0, Community::Answer.count
  end

  test "answering, editing, accepting or removing while the conversation is being removed finds nothing" do
    [ ->(question, _) { reply(question, body: "Tarde") },
      ->(_, answer) { answer.edit(user_id: BETO, body: "Tarde") },
      ->(question, answer) { question.accept(answer.id, user_id: ANA) },
      ->(_, answer) { answer.remove(user_id: BETO) },
      ->(question, _) { question.remove(user_id: ANA) } ].each do |late_action|
      question = publish
      answer = reply(question)
      late_question = Community::Question.find(question.id)

      _, error = while_uncommitted(-> { question.remove(user_id: ANA) }) do
        assert_raises(ActiveRecord::RecordNotFound) { late_action.call(late_question, answer) }
      end

      assert_kind_of ActiveRecord::RecordNotFound, error
      assert_equal [ 0, 0 ], [ Community::Question.count, Community::Answer.count ]
    end
  end

  test "removing the conversation while someone answers, edits, accepts or removes takes everything" do
    [ ->(question, _) { reply(question, body: "Na hora") },
      ->(_, answer) { answer.edit(user_id: BETO, body: "Na hora") },
      ->(question, answer) { question.accept(answer.id, user_id: ANA) },
      ->(_, answer) { answer.remove(user_id: BETO) } ].each do |action|
      question = publish
      answer, accepted = reply(question), reply(question, body: "Aceita")
      question.accept(accepted.id, user_id: ANA)
      late_question = Community::Question.find(question.id)

      while_uncommitted(-> { action.call(question, answer) }) { late_question.remove(user_id: ANA) }

      assert_equal [ 0, 0 ], [ Community::Question.count, Community::Answer.count ]
    end
  end

  test "removing the accepted answer and the conversation at once does not leave one waiting for the other" do
    question = publish
    accepted = reply(question)
    question.accept(accepted.id, user_id: ANA)
    removing_answer = nil

    # Quem apaga a resposta chega entre a trava da conversa e a remoção dela.
    ApplicationRecord.transaction do
      Community::Question.lock.find(question.id)
      removing_answer = Thread.new do
        ApplicationRecord.connection_pool.with_connection do
          assert_raises(ActiveRecord::RecordNotFound) { accepted.remove(user_id: BETO) }
        end
      end
      wait_until_blocked
      Community::Question.find(question.id).remove(user_id: ANA)
    end
    removing_answer.value

    assert_equal [ 0, 0 ], [ Community::Question.count, Community::Answer.count ]
  end

  private
    # Roda o bloco enquanto first já gravou, mas ainda não confirmou. É o pior momento para ele.
    def while_uncommitted(first, &block)
      second = nil
      result = ApplicationRecord.transaction do
        first.call.tap do
          second = Thread.new { ApplicationRecord.connection_pool.with_connection(&block) }
          wait_until_blocked
        end
      end

      [ result, second.value ]
    end

    def wait_until_blocked
      100.times do
        waiting = ApplicationRecord.uncached do
          ApplicationRecord.connection.select_value("SELECT COUNT(*) FROM pg_locks WHERE NOT granted")
        end
        return if waiting.positive?
        sleep 0.02
      end
      flunk "The second request never waited for the first"
    end
end
