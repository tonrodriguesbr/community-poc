require "test_helper"
require_relative "../../conversation_factory"

# Dois envios ao mesmo tempo, cada um na sua conexão. Sem a transação que envolve os outros testes,
# porque uma conexão não vê o que a outra ainda não confirmou.
class Community::ConcurrencyTest < ActiveSupport::TestCase
  include ConversationFactory

  self.use_transactional_tests = false

  teardown { Community::Question.delete_all }

  test "publishing the same conversation twice at once creates one, and both get it" do
    first, second = while_uncommitted(-> { publish }) { publish }

    assert_equal first, second
    assert_equal 1, Community::Question.count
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
