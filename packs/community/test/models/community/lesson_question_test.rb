require "test_helper"
require "action_cable/test_helper"
require_relative "../../conversation_factory"

# As perguntas de aula: quem pode, onde aparecem e a quem avisam.
class Community::LessonQuestionTest < ActiveSupport::TestCase
  include ConversationFactory
  include CoursesTestHelper
  include ActionCable::TestHelper

  INSTRUCTOR = 10
  STRANGER = 99
  COURSE = 1
  LESSON, OTHER_LESSON, TEXT_LESSON = 7, 8, 9

  setup do
    add_course COURSE, members: [ ANA, BETO ], instructors: [ INSTRUCTOR ],
      lessons: { LESSON => true, OTHER_LESSON => true, TEXT_LESSON => false }
    add_course 2, members: [ STRANGER ], instructors: [ STRANGER ], lessons: { 20 => true }
  end

  # Perguntar

  test "asks in a lesson, and the course comes from it" do
    question = ask(video_second: "754")

    assert question.persisted?
    assert_equal [ ANA, LESSON, COURSE, 754, nil, "Não entendi." ],
      question.reload.then { [ it.user_id, it.lesson_id, it.course_id, it.video_second, it.topic, it.body ] }
  end

  test "asks about the whole lesson without a minute, with a video or not" do
    [ [ LESSON, nil ], [ OTHER_LESSON, "" ], [ TEXT_LESSON, nil ], [ TEXT_LESSON, "" ] ].each do |lesson_id, video_second|
      question = ask(lesson_id:, video_second:, body: "#{lesson_id} #{video_second.inspect}")

      assert question.persisted?, question.errors.full_messages.inspect
      assert_nil question.reload.video_second
    end
  end

  test "refuses a text that cannot be published, and keeps what was written" do
    [ nil, " \r\n ", "a" * 5_001 ].each do |body|
      question = ask(body:, video_second: "754")

      assert_not question.persisted?
      assert question.body_error
      assert_equal [ body.to_s.strip, 754 ], [ question.body.to_s, question.video_second ]
    end
    assert_equal 0, Community::Question.count
  end

  test "refuses a minute that is not a whole number from 0 to 86400" do
    [ "-1", "86401", "12.5", "abc", "12abc", "0x10", "9" * 30, [ "5" ], { "a" => "5" } ].each do |video_second|
      question = ask(video_second:)

      assert_not question.persisted?, video_second.inspect
      assert_equal [ "Marque o minuto de novo" ], question.errors[:video_second], video_second.inspect
    end
    [ "0", "86400" ].each { assert ask(video_second: it).persisted?, it }
    assert_equal 2, Community::Question.count
  end

  test "refuses any minute in a lesson without a video" do
    [ "0", "754", "abc" ].each do |video_second|
      question = ask(lesson_id: TEXT_LESSON, video_second:)

      assert_not question.persisted?
      assert_includes question.errors[:video_second], "Esta aula não tem vídeo"
    end
    assert_equal 0, Community::Question.count
  end

  test "keeps the video of the minute, and only with a minute" do
    assert_equal "video 7", ask(video_second: "754").reload.external_video_id
    assert_nil ask(external_video_id: "video 7").reload.external_video_id
  end

  test "refuses a minute of a video the lesson does not have now, and keeps the minute and the text" do
    [ "outro", "", nil ].each do |external_video_id|
      question = ask(video_second: "754", external_video_id:)

      assert_not question.persisted?, external_video_id.inspect
      assert_equal [ Community::Question::VIDEO_CHANGED ], question.errors[:video_second]
      assert_equal [ 754, "Não entendi." ], [ question.video_second, question.body ]
    end
    assert ask(external_video_id: "outro").persisted?
  end

  test "a minute is of the lesson only while it has that video" do
    question, whole = ask(video_second: "754"), ask
    now = -> { Learning.lessons([ LESSON ]).first }
    assert question.minute_in?(now.())

    @courses[COURSE].lessons[LESSON] = "novo"
    assert_not question.minute_in?(now.())
    assert_not whole.minute_in?(now.())
    assert_not Community::Question.new(video_second: 1).minute_in?(now.())

    @courses[COURSE].lessons[LESSON] = "video 7"
    assert question.minute_in?(now.())
  end

  test "the same text in the same minute of another video is a new question" do
    before = ask(video_second: "754")
    @courses[COURSE].lessons[LESSON] = "novo"

    assert_not_equal before, ask(video_second: "754")
    assert_equal 2, Community::Question.count
  end

  test "asking again in the same lesson and minute gives the question that exists" do
    [ nil, "754" ].each { |video_second| assert_equal ask(video_second:), ask(video_second:, body: "\nNão entendi. \r\n") }

    assert_equal 2, Community::Question.count
  end

  test "the same text in another minute, in another lesson or from another person is a new question" do
    questions = [ ask, ask(video_second: "754"), ask(video_second: "755"), ask(lesson_id: OTHER_LESSON), ask(user_id: BETO) ]

    assert questions.all?(&:persisted?)
    assert_equal 5, questions.uniq.size
  end

  test "a lesson that does not exist is not found" do
    [ 0, nil, "abc", "9" * 30 ].each { |lesson_id| assert_raises(ActiveRecord::RecordNotFound) { ask(lesson_id:) } }
  end

  # Quem tem acesso

  test "members and instructors read, ask and answer, and nobody else does" do
    question = ask
    [ ANA, BETO, INSTRUCTOR ].each do |user_id|
      assert_equal question, Community::Question.find_for(user_id, question.id)
      assert ask(user_id:, body: "De #{user_id}").persisted?
      assert reply(question, user_id:, body: "De #{user_id}").persisted?
    end

    before = [ Community::Question.count, Community::Answer.count ]
    [ STRANGER, nil ].each do |user_id|
      [ -> { Community::Question.find_for(user_id, question.id) }, -> { ask(user_id:) }, -> { reply(question, user_id:) } ].each do |action|
        assert_equal COURSE, assert_raises(Community::NoAccess, &action).course_id
      end
    end
    assert_equal before, [ Community::Question.count, Community::Answer.count ]
  end

  test "who lost the access changes nothing, not even what they wrote" do
    question = ask(user_id: ANA)
    answer = reply(question, user_id: BETO)
    question.accept(answer.id, user_id: ANA)
    @courses[COURSE].members.clear
    question, answer = Community::Question.find(question.id), Community::Answer.find(answer.id)

    [ -> { question.edit(user_id: ANA, body: "Outro") }, -> { question.remove(user_id: ANA) }, -> { question.undo_acceptance(user_id: ANA) },
      -> { question.accept(answer.id, user_id: ANA) }, -> { answer.edit(user_id: BETO, body: "Outro") }, -> { answer.remove(user_id: BETO) }
    ].each { |action| assert_raises(Community::NoAccess, &action) }

    assert_equal [ "Não entendi.", answer.id ], question.reload.then { [ it.body, it.accepted_answer_id ] }
    assert_equal "Assim.", answer.reload.body
  end

  test "a conversation of the general space is for everyone" do
    assert Community::Question.find_for(STRANGER, publish.id)
  end

  test "the lists of a lesson and of a course are only for who has access to it" do
    ask
    lesson = Learning.lessons([ LESSON ]).first

    [ STRANGER, nil ].each do |user_id|
      assert_raises(Community::NoAccess) { Community::QuestionList.of_lesson(lesson, user_id:) }
      assert_raises(Community::NoAccess) { Community::QuestionList.of_course(COURSE, user_id:) }
    end
  end

  # Listas

  test "counts every question of the lesson, on any page and with any filter" do
    questions = Array.new(21) { ask(body: "pergunta #{it}") }
    ask(lesson_id: OTHER_LESSON)
    publish
    reply(questions.first)

    assert_equal [ 21, 21, 21 ], [ list, list(page: "2"), list(unanswered: "1") ].map(&:total)

    questions.first.remove(user_id: ANA)
    assert_equal 20, list.total
  end

  test "a lesson without questions counts none" do
    ask(lesson_id: OTHER_LESSON)

    assert_equal 0, list.total
  end

  test "the general space never brings a question of a lesson" do
    general = Array.new(20) { publish(body: "geral #{it}") }
    5.times { ask(body: "aula #{it}") }

    list = Community::QuestionList.new
    assert_equal [ general.reverse, nil ], [ list.questions, list.next_page ]
    assert_equal general.reverse, Community::QuestionList.new(unanswered: "1").questions
    Identity.topics.each { assert Community::QuestionList.new(topic: it.key).questions.all?(&:general?) }
  end

  test "the list of a lesson brings only its questions, by the latest activity, twenty per page" do
    publish
    ask(lesson_id: OTHER_LESSON)
    old, *others = Array.new(21) { ask(body: "pergunta #{it}") }
    assert_equal [ others.reverse, 2 ], list.then { [ it.questions, it.next_page ] }
    assert_equal [ old ], list(page: "2").questions

    travel(1.hour) { reply(old) }
    assert_equal old, list.questions.first
  end

  test "the list of a course brings the questions of all its lessons, and only the unanswered when asked" do
    publish
    ask(user_id: STRANGER, lesson_id: 20)
    waiting = ask(lesson_id: TEXT_LESSON)
    reply(answered = ask(lesson_id: OTHER_LESSON), user_id: ANA)

    assert_equal [ answered, waiting ], course_list.questions
    assert_equal [ waiting ], course_list(unanswered: "1").questions
    assert_nil course_list(topic: "rails").topic
  end

  test "the course page invites with two questions, first the unanswered, each group by the latest activity" do
    answered, busy, old, recent = %w[ a b c d ].map { ask(body: it) }
    [ answered, busy ].each { |question| travel(1.hour) { reply(question) } }
    ask(user_id: STRANGER, lesson_id: 20)
    publish
    assert_equal [ recent, old ], course_list.highlights

    reply(recent)
    travel(2.hours) { reply(busy, body: "Outra") }
    assert_equal [ old, busy ], course_list.highlights
  end

  test "counts the people waiting for a first answer, once each, without who is looking" do
    2.times { ask(user_id: ANA, body: "ana #{it}") }
    ask(user_id: INSTRUCTOR)
    waiting = ask(user_id: BETO)
    ask(user_id: STRANGER, lesson_id: 20)
    assert_equal [ 2, 2, 3 ], [ ANA, BETO, 1_000 ].map { |user_id| course_list.people_waiting(except: user_id) }

    reply(waiting, user_id: BETO)
    assert_equal 1, course_list.people_waiting(except: ANA)
  end

  test "counts every question without an answer, as the filtered list shows them" do
    assert_equal 0, course_list.unanswered_count

    mine, answered = ask(user_id: ANA), ask(user_id: BETO)
    ask(user_id: ANA, body: "Outra")
    ask(user_id: STRANGER, lesson_id: 20)
    # Uma resposta basta, mesmo sem ser aceita.
    reply(answered)

    assert_equal 2, course_list.unanswered_count
    assert_equal 2, course_list(unanswered: "1").questions.size

    reply(mine, user_id: ANA)
    assert_equal 1, course_list.unanswered_count
  end

  # Mudar

  test "editing a question changes only its text" do
    question = ask(video_second: "754")

    assert question.edit(user_id: ANA, body: "Melhor", topic: "rails", video_second: "1", lesson_id: OTHER_LESSON, course_id: 2)
    assert_equal [ "Melhor", nil, 754, LESSON, COURSE ],
      question.reload.then { [ it.body, it.topic, it.video_second, it.lesson_id, it.course_id ] }
  end

  test "editing to a text already asked in the same lesson and minute is refused, and in another minute is not" do
    ask(body: "Repetida", video_second: "754")
    same, other = ask(body: "Uma", video_second: "754"), ask(body: "Outra", video_second: "10")

    assert_not same.edit(user_id: ANA, body: "Repetida")
    assert_equal "Você já publicou este texto", same.body_error
    assert other.edit(user_id: ANA, body: "Repetida")
  end

  test "an instructor changes neither the question nor the answer of someone else" do
    question = ask(user_id: ANA)
    answer = reply(question, user_id: BETO)

    [ -> { question.edit(user_id: INSTRUCTOR, body: "Outro") }, -> { question.remove(user_id: INSTRUCTOR) },
      -> { question.accept(answer.id, user_id: INSTRUCTOR) }, -> { question.accept(answer.id, user_id: BETO) },
      -> { answer.edit(user_id: INSTRUCTOR, body: "Outro") }, -> { answer.remove(user_id: INSTRUCTOR) }, -> { answer.remove(user_id: ANA) }
    ].each { |action| assert_raises(Community::NotAuthor, &action) }
  end

  test "whoever asked accepts an answer, and removing the question takes the answers" do
    question = ask
    question.accept(reply(question, user_id: INSTRUCTOR).id, user_id: ANA)
    assert question.solved?

    question.remove(user_id: ANA)
    assert_equal [ 0, 0 ], [ Community::Question.count, Community::Answer.count ]
  end

  test "shows as instructor only who teaches the course of the question now" do
    add_course 1, members: [ ANA, INSTRUCTOR ], instructors: [ INSTRUCTOR ], lessons: { LESSON => true }
    question = ask

    assert_equal [ true, false, false, false ], [ INSTRUCTOR, ANA, STRANGER, nil ].map { question.instructor?(it) }
    assert_not publish.instructor?(INSTRUCTOR)

    @courses[COURSE].instructors.clear
    assert_not question.instructor?(INSTRUCTOR)
  end

  # Tempo real

  test "every change signals who has the list of that lesson open, without text or person" do
    question = ask
    actions = [
      -> { ask(body: "segredo") }, -> { @answer = reply(question, body: "segredo") }, -> { question.accept(@answer.id, user_id: ANA) },
      -> { @answer.edit(user_id: BETO, body: "outro segredo") }, -> { question.edit(user_id: ANA, body: "mais um") },
      -> { @answer.remove(user_id: BETO) }, -> { question.remove(user_id: ANA) }
    ]

    assert_no_broadcasts(Community::Question.lesson_stream(OTHER_LESSON)) do
      actions.each { |action| assert_broadcasts(Community::Question.lesson_stream(LESSON), 1, &action) }
    end
    assert_no_match(/segredo|mais um/, broadcasts(Community::Question.lesson_stream(LESSON)).join)
  end

  test "a conversation of the general space signals no lesson" do
    assert_no_broadcasts(Community::Question.lesson_stream(nil)) { publish }
  end

  # Banco

  test "the database refuses a row that is of a lesson and of the general space, or of neither" do
    whole = { user_id: ANA, body: "Direto", topic: nil, lesson_id: LESSON, course_id: COURSE, video_second: nil, external_video_id: nil }

    [ { topic: "rails" }, { lesson_id: nil }, { course_id: nil }, { lesson_id: nil, course_id: nil }, { video_second: -1 }, { video_second: 86_401 },
      { topic: "rails", lesson_id: nil, course_id: nil, video_second: 5 }, { external_video_id: "a" } ].each do |change|
      assert_raises(ActiveRecord::CheckViolation, change.inspect) { insert(whole.merge(change)) }
    end
    assert insert(whole)
    assert_raises(ActiveRecord::RecordNotUnique) { insert(whole) }
  end

  private
    def list(**) = Community::QuestionList.of_lesson(Learning.lessons([ LESSON ]).first, user_id: ANA, **)

    def course_list(**) = Community::QuestionList.of_course(COURSE, user_id: ANA, **)

    def insert(row) = Community::Question.transaction(requires_new: true) { Community::Question.insert!(row) }
end
