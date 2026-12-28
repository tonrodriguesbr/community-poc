require "test_helper"
require_relative "../../conversation_factory"

class Community::QuestionListTest < ActiveSupport::TestCase
  include ConversationFactory

  test "a topic brings only its conversations, and no topic brings all" do
    rails = publish(topic: "rails")
    jobs = publish(topic: "jobs")

    assert_equal [ jobs ], list(topic: "jobs").questions
    assert_equal [], list(topic: "testing").questions
    assert_equal [ jobs, rails ], list.questions
  end

  test "a topic out of the list counts as none" do
    question = publish

    [ "cobol", "", "Rails" ].each do |topic|
      assert_nil list(topic:).topic
      assert_equal [ question ], list(topic:).questions, topic.inspect
    end
  end

  test "unanswered brings only the ones nobody answered, not even the author" do
    waiting = publish(body: "esperando")
    reply(publish(body: "respondida"))
    reply(publish(body: "respondida por quem começou"), user_id: ANA)
    solved = publish(body: "resolvida")
    solved.accept(reply(solved).id, user_id: ANA)

    assert_equal [ waiting ], list(unanswered: "1").questions
    [ nil, "", "0", "true" ].each { |unanswered| assert_equal 4, list(unanswered:).questions.size, unanswered.inspect }
  end

  test "topic and unanswered narrow the list together" do
    publish(topic: "jobs", body: "outro assunto")
    reply(publish(topic: "rails", body: "respondida"))
    waiting = publish(topic: "rails", body: "esperando")

    assert_equal [ waiting ], list(topic: "rails", unanswered: "1").questions
  end

  test "an answered conversation goes back to unanswered when its only answer goes" do
    question = publish
    only = reply(question)
    assert_empty list(unanswered: "1").questions

    only.destroy
    assert_equal [ question ], list(unanswered: "1").questions
  end

  test "twenty conversations are one page, and twenty-one are two" do
    questions = Array.new(20) { publish(body: "conversa #{it}") }
    assert_equal [ questions.reverse, nil, nil ], list.then { [ it.questions, it.previous_page, it.next_page ] }

    questions << publish(body: "mais uma")
    assert_equal [ questions.last(20).reverse, nil, 2 ], list.then { [ it.questions, it.previous_page, it.next_page ] }
    assert_equal [ questions.first(1), 1, nil ], list(page: "2").then { [ it.questions, it.previous_page, it.next_page ] }
  end

  test "the pages follow the latest activity and count only what the filters bring" do
    old = publish(body: "a mais antiga")
    21.times { publish(topic: "jobs", body: "conversa #{it}") }
    assert_equal [ old ], list(page: "2").questions.last(1)
    assert_nil list(topic: "rails").next_page

    travel(1.hour) { reply(old) }
    assert_equal old, list.questions.first
    assert_equal [ 2, 2 ], list(page: "2").then { [ it.page, it.questions.size ] }
  end

  test "a page that is not one is the first, and one after the end is the last" do
    21.times { publish(body: "conversa #{it}") }

    [ nil, "", "0", "-1", "abc", "2abc", "1.5", "2\n" ].each { assert_equal 1, list(page: it).page, it.inspect }
    [ "2", "999", "9" * 30 ].each do |page|
      assert_equal [ 2, 1 ], list(page:).then { [ it.page, it.questions.size ] }, page
    end
    assert_equal 1, list(topic: "jobs", page: "999").page
  end

  private
    def list(...) = Community::QuestionList.new(...)
end
