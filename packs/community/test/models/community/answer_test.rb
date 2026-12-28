require "test_helper"
require "action_cable/test_helper"
require_relative "../../conversation_factory"

class Community::AnswerTest < ActiveSupport::TestCase
  include ConversationFactory
  include ActionCable::TestHelper

  setup { @question = publish }

  test "publishes after the others, from anyone, whoever started the conversation included" do
    first = reply(@question, body: "Primeira")
    second = reply(@question, user_id: ANA, body: "Segunda")

    assert_equal [ first, second ], @question.reload.answers.to_a
    assert_equal [ BETO, ANA ], @question.answers.map(&:user_id)
  end

  test "the answers go from the oldest to the newest, and by id at the same instant" do
    now = Time.current
    late, early, tied = [ now, now - 1.hour, now ].map.with_index { |time, n| answer(@question, body: "#{n}", created_at: time) }

    assert_equal [ early, late, tied ], @question.reload.answers.to_a
  end

  test "the same person publishing the same text gets the answer that exists" do
    first = reply(@question, body: "Assim.")

    assert_equal first, reply(@question, body: "\r\nAssim.  ")
    assert_equal 1, Community::Answer.count
  end

  test "the same text from another person or in another conversation is a new answer" do
    answers = [ reply(@question), reply(@question, user_id: ANA), reply(publish(body: "Outra")) ]

    assert_equal 3, answers.uniq.size
    assert answers.all?(&:persisted?)
  end

  test "without a text, or with 5,001 characters, refuses, keeps what was written and records nothing" do
    { nil => "O texto não pode ficar em branco", " \r\n " => "O texto não pode ficar em branco",
      "a" * 5_001 => "O texto precisa ter no máximo 5000 caracteres" }.each do |body, error|
      refused = reply(@question, body:)

      assert_not refused.persisted?
      assert_equal [ error ], refused.errors.full_messages
      assert_equal body.to_s.strip, refused.body.to_s
    end
    assert_equal 0, Community::Answer.count
    assert reply(@question, body: "a" * 5_000).persisted?
  end

  # Tempo real

  test "signals only who has this conversation open, without text or person" do
    other = publish(body: "Outra")

    assert_no_broadcasts(stream_of(other)) do
      assert_broadcast_on(stream_of(@question), "conversation_#{@question.id}") { reply(@question, body: "segredo") }
    end
  end

  test "an answer refused or repeated signals nothing" do
    reply(@question)

    assert_no_broadcasts(stream_of(@question)) do
      reply(@question)
      reply(@question, body: "")
    end
  end

  test "an answer stays published when the signal fails" do
    with_broken_channel { assert reply(@question).persisted? }

    assert_equal 1, @question.answers.count
  end

  private
    def stream_of(question) = Turbo::StreamsChannel.send(:stream_name_from, question)

    def with_broken_channel
      Turbo::StreamsChannel.define_singleton_method(:broadcast_stream_to) { |*, **| raise "sem conexão" }
      yield
    ensure
      Turbo::StreamsChannel.singleton_class.remove_method(:broadcast_stream_to)
    end
end
