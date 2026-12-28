require "test_helper"

# Dois envios ao mesmo tempo, cada um na sua conexão. Sem a transação que envolve os outros testes,
# porque uma conexão não vê o que a outra ainda não confirmou.
class Identity::ConcurrencyTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  setup { @user = Identity::User.create!(name: "Ana", email: "ana@x.com", password: "segredo-da-ana") }

  teardown { [ Identity::Interest, Identity::User ].each(&:delete_all) }

  test "choosing the topics twice at once keeps the last choice, without repeating any" do
    second = nil
    ApplicationRecord.transaction do
      assert @user.choose_topics(learn: %w[ rails jobs ])
      second = Thread.new do
        ApplicationRecord.connection_pool.with_connection do
          Identity::User.find(@user.id).choose_topics(learn: %w[ rails testing ])
        end
      end
      wait_until_blocked
    end

    assert second.value
    assert_equal %w[ rails testing ], Identity::Interest.where(user_id: @user.id).pluck(:topic).sort
  end

  private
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
