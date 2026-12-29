require "test_helper"
require_relative "../../conversation_factory"

# As conversas da página inicial: quais, em que ordem e por quê.
class Community::WeeklyPicksTest < ActiveSupport::TestCase
  include ConversationFactory
  include CoursesTestHelper
  include PreferencesTestHelper

  CAIO = 3
  LESSON, OTHER_LESSON = 7, 8

  setup do
    add_course 1, title: "PostgreSQL", members: [ ANA, BETO ], lessons: { LESSON => true, OTHER_LESSON => true }
    add_course 2, members: [ BETO, CAIO ], lessons: { 20 => true }
  end

  test "goes from the strongest reason to the weakest, and stops at the limit" do
    recent = general("recente", topic: "jobs", answered: true)
    unanswered = general("sem resposta", topic: "jobs")
    learn = general("aprender", topic: "testing", answered: true)
    help = general("ajudar", topic: "rails", answered: true)
    lesson = ask(user_id: BETO, body: "da aula")
    reply(mine = ask(body: "minha"))
    @watching[ANA] = LESSON

    with_preferences(ANA, helping_topics: %w[ rails ], learning_topics: %w[ testing ]) do
      expected = { mine => :answered_you, lesson => :current_lesson, help => :can_help, learn => :wants_to_learn, unanswered => :unanswered, recent => :recent }
      assert_equal expected.transform_keys(&:id).to_a, picks(limit: 10)
      assert_equal expected.transform_keys(&:id).first(3), picks
    end
  end

  test "a conversation with two reasons shows once, with the first" do
    both = general("dois motivos", topic: "rails")

    with_preferences(ANA, helping_topics: %w[ rails ], learning_topics: %w[ rails ]) { assert_equal [ [ both.id, :can_help ] ], picks }
  end

  test "inside a reason, the latest activity comes first" do
    old, recent = general("a", answered: true), general("b", answered: true)
    travel(1.hour) { reply(old, user_id: CAIO, body: "Mais uma") }

    travel(2.hours) { assert_equal [ old.id, recent.id ], picks.map(&:first) }
  end

  test "tells the beginning of the text and where it comes from" do
    question, general = ask(user_id: BETO, body: "Um **texto**"), general("geral", topic: "rails")

    assert_equal [ [ general.id, "geral", "Rails" ], [ question.id, "Um texto", "PostgreSQL" ] ],
      Community.relevant_questions(user_id: ANA).map { [ it.id, it.excerpt, it.origin ] }
  end

  test "tells how many answers each one has" do
    none, one, three = general("nenhuma"), general("uma", answered: true), general("três", answered: true)
    2.times { reply(three, user_id: BETO, body: "Mais #{it}") }

    assert_equal({ none.id => 0, one.id => 1, three.id => 3 },
      Community.relevant_questions(user_id: ANA).to_h { [ it.id, it.answers_count ] })
  end

  # Responderam à sua pergunta

  test "an answer is news until the person accepts one, answers back, or fourteen days pass" do
    question = publish
    answer = reply(question)
    assert_equal [ [ question.id, :answered_you ] ], picks
    travel(14.days - 1.minute) { assert_equal [ [ question.id, :answered_you ] ], picks }
    travel(15.days) { assert_empty picks }

    question.accept(answer.id, user_id: ANA)
    assert_empty picks
    question.undo_acceptance(user_id: ANA)

    travel 1.minute
    reply(question, user_id: ANA, body: "Obrigada")
    assert_empty picks
    travel 1.minute
    reply(question, body: "De nada")
    assert_equal [ [ question.id, :answered_you ] ], picks
  end

  test "an answer of the person themself is not news" do
    reply(publish, user_id: ANA)

    assert_empty picks
  end

  # Fica de fora

  test "leaves out what the person asked or already answered" do
    publish
    reply(general("respondi"), user_id: ANA)
    reply(ask(user_id: BETO), user_id: ANA)
    @watching[ANA] = LESSON

    with_preferences(ANA, helping_topics: %w[ rails ], learning_topics: %w[ rails ]) { assert_empty picks }
  end

  test "asks for no help in what is solved" do
    question = general("resolvida", topic: "rails")
    question.accept(reply(question, user_id: CAIO).id, user_id: BETO)

    with_preferences(ANA, helping_topics: %w[ rails ]) { assert_equal [ [ question.id, :recent ] ], picks }
  end

  test "never brings a course the person has no access to, not even their own questions" do
    ask(user_id: CAIO, lesson_id: 20)
    reply(mine = ask)
    assert_equal [ [ mine.id, :answered_you ] ], picks

    @courses[1].members.delete(ANA)
    @watching[ANA] = LESSON
    assert_empty picks
  end

  test "a question of an accessible course appears only for its lesson or without an answer" do
    ask(user_id: BETO, body: "respondida", lesson_id: OTHER_LESSON).then { reply(it) }
    waiting = ask(user_id: BETO, lesson_id: OTHER_LESSON)
    @watching[ANA] = LESSON

    assert_equal [ [ waiting.id, :unanswered ] ], picks
  end

  test "a new account sees the unanswered and the recent of the general space" do
    ask(user_id: BETO)
    answered, waiting = general("respondida", answered: true), general("esperando")

    assert_equal [ [ waiting.id, :unanswered ], [ answered.id, :recent ] ], picks(user_id: 1_000)
  end

  test "is empty when there is nothing" do
    assert_empty picks
  end

  private
    def general(body, topic: "jobs", answered: false)
      publish(user_id: BETO, topic:, body:).tap { reply(it, user_id: CAIO) if answered }
    end

    def picks(user_id: ANA, **) = Community.relevant_questions(user_id:, **).map { [ it.id, it.reason ] }
end
