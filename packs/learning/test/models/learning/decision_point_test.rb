require "test_helper"
require_relative "../../course_factory"

class Learning::DecisionPointTest < ActiveSupport::TestCase
  include CourseFactory
  include AccountsTestHelper

  OTHER_VIDEO = "_G9wgHlFSQA"

  setup do
    @course = create_course(sections: [ 2 ])
    @lesson, @other_lesson = @course.lessons.to_a
  end

  # Criar

  test "reads a typed minute, and nothing that is not one" do
    { "12:34" => 754, "1:02:30" => 3_750, "0:05" => 5, " 12:34 " => 754, "90:00" => 5_400, "00:00:07" => 7 }.each do |text, second|
      assert_equal second, Learning::DecisionPoint.parse_minute(text), text
    end
    [ "12:60", "12", "abc", "", nil, "1:2:30", "1:60:00", "-1:30", "12:34:56:01", "12:3", "12:34\n0:05" ].each do |text|
      assert_nil Learning::DecisionPoint.parse_minute(text), text.inspect
    end
  end

  test "a decision needs a minute after the start" do
    [ "12:60", "12", "abc", "0:00", "", nil, "25:00:00" ].each do |minute|
      decision = add_decision(@lesson, minute:)

      assert_equal [ "Escreva o minuto como 12:34" ], decision.errors[:video_second], minute.inspect
      assert_equal minute.to_s, decision.minute
    end
    assert_empty Learning::DecisionPoint.all
  end

  test "keeps the question and the options in order, for the video the lesson has" do
    decision = add_decision(@lesson, minute: "12:34", question: " Qual? ", options: [ "Um", "Dois ", "", "Três" ]).reload

    assert_equal [ 754, "Qual?", %w[ Um Dois Três ], "dQw4w9WgXcQ", "12:34" ],
      [ decision.video_second, decision.question, decision.options.map(&:body), decision.external_video_id, decision.minute ]
  end

  test "lists the decisions in the order of the video" do
    late, early = add_decision(@lesson, minute: "10:00"), add_decision(@lesson, minute: "2:00")
    add_decision(@other_lesson, minute: "1:00")

    assert_equal [ early, late ], @lesson.reload.current_decisions
  end

  test "needs from 2 to 4 options, without counting the blank ones" do
    [ [], [ "Um" ], [ "Um", " " ], %w[ 1 2 3 4 5 ], nil ].each do |options|
      assert_equal [ "Escreva de 2 a 4 opções" ], add_decision(@lesson, options:).errors[:options], options.inspect
    end
    assert_empty add_decision(@lesson, options: [ "1", "", "2", "3", " ", "4" ]).errors
  end

  test "refuses equal options, whatever the case and the spaces" do
    [ %w[ B-tree b-TREE ], [ "Índice", "GIN", "índice" ], [ "um  índice", "Um índice" ] ].each do |options|
      assert_equal [ "Há duas opções iguais" ], add_decision(@lesson, options:).errors[:options], options.inspect
    end
  end

  test "limits the size of the question and of the options" do
    assert add_decision(@lesson, question: "a" * 301).errors.include?(:question)
    assert add_decision(@lesson, question: " ").errors.include?(:question)
    assert add_decision(@lesson, options: [ "a", "b" * 121 ]).errors.any?
    assert_empty Learning::DecisionPoint.all

    assert_empty add_decision(@lesson, question: "a" * 300, options: [ "a", "b" * 120 ]).errors
  end

  test "one active decision per second of the same lesson" do
    first = add_decision(@lesson, minute: "12:34")

    assert_equal [ "Já existe uma decisão em 12:34" ], add_decision(@lesson, minute: "0:12:34").errors[:video_second]
    assert_empty add_decision(@other_lesson, minute: "12:34").errors
    assert_empty add_decision(@lesson, minute: "12:35").errors

    first.update!(archived_at: Time.current)
    assert_empty add_decision(@lesson, minute: "12:34").errors
  end

  test "what was typed comes back with the error" do
    decision = add_decision(@lesson, minute: "x", question: "", options: [ "", "Um" ])

    assert_equal [ "x", [ "", "Um" ] ], [ decision.minute, decision.typed_options ]
  end

  test "is not saved for a video the lesson no longer has" do
    [ OTHER_VIDEO, "", nil ].each do |video_id|
      assert add_decision(@lesson, video_id:).errors.of_kind?(:base, :video_changed), video_id.inspect
    end
    assert_empty Learning::DecisionPoint.all
  end

  test "only an active video lesson takes a decision" do
    text = create_lesson(@course.sections.first, kind: "text", body: "Texto", external_video_id: nil, external_video_author: nil)
    @other_lesson.update!(archived_at: Time.current)

    [ text, @other_lesson ].each { |lesson| assert_raises(ActiveRecord::RecordNotFound) { add_decision(lesson) } }
  end

  # Enviar de novo o formulário de criação

  test "the same form sent again keeps one decision, with what was sent last" do
    token = SecureRandom.uuid
    first = add_decision(@lesson, token:, options: %w[ Um Dois Três ])
    second = add_decision(@lesson, token:, minute: "1:00", question: "Outra?", options: %w[ Dois Um ])

    assert_equal first, second
    assert_equal [ [ 60, "Outra?", %w[ Dois Um ] ] ], Learning::DecisionPoint.all.map { [ it.video_second, it.question, it.options.map(&:body) ] }
    assert_raises(ActiveRecord::RecordNotFound) { add_decision(@other_lesson, token:) }
  end

  test "sent again after the first answer, only the minute may change" do
    enroll(ANA, @course)
    token = SecureRandom.uuid
    decision = add_decision(@lesson, token:)
    choose(ANA, decision)

    [ { question: "Outra?" }, { options: %w[ GIN B-tree ] }, { options: %w[ B-tree GIN Hash ] }, { options: [] } ].each do |other|
      resent = add_decision(@lesson, token:, minute: "5:00", **other)

      assert resent.errors.of_kind?(:base, :answered), other.inspect
      # A tela mostra a pergunta e as opções como os alunos as viram.
      assert_equal [ "Que índice você criaria?", %w[ B-tree GIN ] ], [ resent.question, resent.options.map(&:body) ]
    end
    assert_equal 30, decision.reload.video_second

    assert_empty add_decision(@lesson, token:, minute: "5:00").errors
    assert_equal [ 300, [ 1, 0 ] ], decision.reload.then { |saved| [ saved.video_second, counts_for(ANA, saved) ] }
  end

  test "sent again after it was archived, nothing changes" do
    token = SecureRandom.uuid
    decision = add_decision(@lesson, token:).tap { it.update!(archived_at: Time.current) }

    assert add_decision(@lesson, token:, minute: "5:00", question: "Outra?").errors.of_kind?(:base, :archived)
    assert_equal [ 30, "Que índice você criaria?" ], decision.reload.then { [ it.video_second, it.question ] }
  end

  # Editar, remover e arquivar

  test "without answers, the minute, the question and the options may change" do
    decision = add_decision(@lesson, options: %w[ Um Dois Três ])

    assert decision.revise(minute: "1:02:30", question: "Outra?", options: %w[ Dois Quatro ])
    assert_equal [ 3_750, "Outra?", %w[ Dois Quatro ] ], decision.reload.then { [ it.video_second, it.question, it.options.map(&:body) ] }
    assert_equal 2, Learning::DecisionOption.count
  end

  test "a revision follows the rules of a new decision" do
    add_decision(@lesson, minute: "1:00")
    decision = add_decision(@lesson)

    { { minute: "x" } => :video_second, { minute: "1:00" } => :video_second, { question: " " } => :question,
      { options: %w[ Um ] } => :options, { options: %w[ Um um ] } => :options }.each do |change, field|
      assert_not decision.revise(minute: "0:30", question: "Outra?", options: %w[ Um Dois ], **change), change.inspect
      assert_includes decision.errors.attribute_names, field
      assert_equal [ 30, "Que índice você criaria?", %w[ B-tree GIN ] ], decision.reload.then { [ it.video_second, it.question, it.options.map(&:body) ] }
      decision = Learning::DecisionPoint.find(decision.id)
    end
    assert decision.revise(minute: "0:30", question: "A mesma, no mesmo minuto?", options: %w[ Um Dois ])
  end

  test "with answers, only the minute may change, and the answers stay" do
    enroll(ANA, @course)
    decision = add_decision(@lesson)
    choose(ANA, decision, 1)

    [ { question: "Outra?", options: %w[ B-tree GIN ] }, { question: "Que índice você criaria?", options: %w[ B-tree Hash ] } ].each do |text|
      assert_not Learning::DecisionPoint.find(decision.id).revise(minute: "5:00", **text)
    end
    assert_equal 30, decision.reload.video_second

    assert decision.revise(minute: "5:00")
    assert_equal [ 300, "Que índice você criaria?", [ 0, 1 ] ], decision.reload.then { [ it.video_second, it.question, counts_for(ANA, it) ] }
  end

  test "a decision archived after someone answered it says so, whatever is sent" do
    enroll(ANA, @course)
    token = SecureRandom.uuid
    decision = add_decision(@lesson, token:)
    choose(ANA, decision)
    decision.archive

    resent = add_decision(@lesson, token:, question: "Outra?", options: %w[ Sim Não ])
    revised = Learning::DecisionPoint.find(decision.id).tap { it.revise(minute: "5:00", question: "Outra?", options: %w[ Sim Não ]) }
    [ resent, revised ].each { assert_equal [ "Esta decisão foi arquivada" ], it.errors[:base] }
  end

  test "a decision that was archived, or is of a video the lesson no longer has, is not revised" do
    archived, of_old_video = add_decision(@lesson), add_decision(@other_lesson)
    archived.update!(archived_at: Time.current)
    @other_lesson.update_columns(external_video_id: OTHER_VIDEO)

    { archived => :archived, of_old_video => :video_changed }.each do |decision, reason|
      decision = Learning::DecisionPoint.find(decision.id)
      assert_not decision.revise(minute: "5:00", question: "Outra?", options: %w[ Um Dois ])
      assert decision.errors.of_kind?(:base, reason), reason.inspect
      assert_equal [ 30, "Que índice você criaria?" ], decision.reload.then { [ it.video_second, it.question ] }
    end
  end

  test "a decision is removed only while nobody has answered it" do
    enroll(ANA, @course)
    decision, answered = add_decision(@lesson), add_decision(@lesson, minute: "1:00")
    choose(ANA, answered)

    assert_equal [ :removed, :answered ], [ decision.remove, answered.remove ]
    assert_equal [ answered ], Learning::DecisionPoint.all
    assert_equal 2, Learning::DecisionOption.count
    assert_equal 1, Learning::DecisionAnswer.count
  end

  test "a decision is archived only after someone has answered it, and the answers stay" do
    enroll(ANA, @course)
    decision, answered = add_decision(@lesson), add_decision(@lesson, minute: "1:00")
    choose(ANA, answered)

    assert_equal [ :not_answered, :archived, :archived ], [ decision.archive, answered.archive, answered.archive ]
    assert_equal :archived, answered.remove
    assert_equal [ decision ], @lesson.reload.current_decisions
    assert_equal [ answered.id ], Learning::DecisionAnswer.pluck(:decision_point_id)
    assert_empty add_decision(@lesson, minute: "1:00").errors
  end

  test "only the admin and who teaches the course reach its decisions" do
    @admins << ADMIN
    decision = add_decision(@lesson)
    in_archived_lesson = add_decision(@other_lesson)
    enroll(ANA, @course)
    @other_lesson.update!(archived_at: Time.current)
    create_course(instructors: [ OTHER_INSTRUCTOR ])
    reached_by = ->(user_id) { Learning::DecisionPoint.manageable_by(user_id).to_a }

    %w[ draft published archived ].each do |status|
      @course.update!(status:)
      [ INSTRUCTOR, ADMIN ].each { |user_id| assert_equal [ decision ], reached_by.(user_id), [ status, user_id ].inspect }
      [ ANA, OTHER_INSTRUCTOR, nil ].each { |user_id| assert_empty reached_by.(user_id), [ status, user_id ].inspect }
    end
    assert_not_includes reached_by.(ADMIN), in_archived_lesson

    @course.course_instructors.create!(user_id: OTHER_INSTRUCTOR)
    @course.remove_instructor(INSTRUCTOR, by: ADMIN)
    assert_empty reached_by.(INSTRUCTOR)
  end

  # Responder

  test "an answer is kept once, and the first one stays" do
    enroll(ANA, @course)
    decision = add_decision(@lesson)

    assert_equal [ :answered, :answered ], [ choose(ANA, decision, 1), choose(ANA, decision, 0) ]
    assert_equal [ decision.options.second.id ], decision.answers.pluck(:decision_option_id)
    assert_equal [ 0, 1 ], counts_for(ANA, decision)
  end

  test "only who is enrolled answers, and nobody else is counted" do
    @admins << ADMIN
    decision = add_decision(@lesson)

    [ ANA, INSTRUCTOR, ADMIN, nil ].each { |user_id| assert_equal :forbidden, choose(user_id, decision), user_id.inspect }
    assert_empty Learning::DecisionAnswer.all
    assert_empty Learning::LessonProgress.all

    enroll(INSTRUCTOR, @course)
    assert_equal :answered, choose(INSTRUCTOR, decision)
  end

  test "an option of another decision, or none, is not an answer" do
    enroll(ANA, @course)
    decision, other = add_decision(@lesson), add_decision(@lesson, minute: "1:00")

    [ other.options.first.id, nil, "", "abc" ].each do |option_id|
      assert_equal :invalid, decision.answer(user_id: ANA, option_id:, seen: decision.fingerprint), option_id.inspect
    end
    assert_empty Learning::DecisionAnswer.all
    assert_empty Learning::LessonProgress.all
  end

  test "an answer to a text the person did not read is refused, unless only the minute changed" do
    enroll(ANA, @course)
    token = SecureRandom.uuid
    decision = add_decision(@lesson, token:)
    page = { option_id: decision.options.first.id, seen: decision.fingerprint }

    [ { question: "Outra?" }, { options: %w[ GIN B-tree ] }, { options: [ "B-tree", "GIN", "Hash" ] } ].each do |change|
      add_decision(@lesson, token:, **change)
      assert_equal :changed, Learning::DecisionPoint.find(decision.id).answer(user_id: ANA, **page), change.inspect
      assert_equal :changed, Learning::DecisionPoint.find(decision.id).answer(user_id: ANA, **page, seen: nil)
      add_decision(@lesson, token:)
    end
    assert_empty Learning::DecisionAnswer.all

    fresh = Learning::DecisionPoint.find(decision.id)
    page = { option_id: fresh.options.first.id, seen: fresh.fingerprint }
    add_decision(@lesson, token:, minute: "9:00")
    assert_equal :answered, fresh.answer(user_id: ANA, **page)
  end

  test "a decision that left the lesson takes no answer" do
    enroll(ANA, @course)
    answer = ->(decision) { choose(ANA, decision) }

    archived = add_decision(@lesson).tap { it.update!(archived_at: Time.current) }
    assert_raises(ActiveRecord::RecordNotFound) { answer.(archived) }

    of_old_video = add_decision(@lesson)
    @lesson.update_columns(external_video_id: OTHER_VIDEO)
    assert_raises(ActiveRecord::RecordNotFound) { answer.(of_old_video) }

    of_archived_lesson = add_decision(@other_lesson)
    @other_lesson.update!(archived_at: Time.current)
    assert_raises(ActiveRecord::RecordNotFound) { answer.(of_archived_lesson) }

    assert_empty Learning::DecisionAnswer.all
  end

  # A divisão

  test "nobody sees the division before answering, not even an instructor who is enrolled" do
    [ ANA, BETO, INSTRUCTOR ].each { enroll(it, @course) }
    decision = add_decision(@lesson)
    choose(BETO, decision)

    [ ANA, INSTRUCTOR, OTHER_INSTRUCTOR, 99, nil ].each { |user_id| assert_nil decision.division_for(user_id), user_id.inspect }

    choose(ANA, decision, 1)
    assert_equal [ 1, 1 ], counts_for(ANA, decision)
    assert_nil decision.division_for(INSTRUCTOR)
  end

  test "who looks after the course and is not enrolled sees it without answering" do
    @admins << ADMIN
    decision = add_decision(@lesson)
    assert_equal 0, decision.division_for(INSTRUCTOR).total

    enroll(ANA, @course)
    choose(ANA, decision)

    [ INSTRUCTOR, ADMIN ].each do |user_id|
      division = decision.division_for(user_id)
      assert_equal [ nil, 1, false ], [ division.chosen_option_id, division.total, division.alone? ]
      assert_equal [ 1, 0 ], counts_for(user_id, decision)
    end
  end

  test "counts each option, marks the person's own and tells nobody's name" do
    people = (100..107).to_a.each { enroll(it, @course) }
    decision = add_decision(@lesson, options: %w[ Um Dois Três ])
    people.each_with_index { |user_id, index| choose(user_id, decision, index < 3 ? 0 : 1) }

    division = decision.division_for(100)
    assert_equal [ 3, 5, 0 ], counts_for(100, decision)
    assert_equal [ 8, true, false, false ], [ division.total, division.chose?(decision.options.first), division.chose?(decision.options.second), division.alone? ]
    assert_equal %i[ chosen_option_id counts total ], division.members
    assert_empty people & [ *division.counts.values, division.total ]
  end

  test "the first person to answer has nobody to compare with" do
    enroll(ANA, @course)
    decision = add_decision(@lesson)
    choose(ANA, decision)

    assert_predicate decision.division_for(ANA), :alone?
  end

  # Responder conta como começar a aula

  test "answering starts the lesson, from its beginning, and it can no longer be removed" do
    enrollment = enroll(ANA, @course)
    choose(ANA, add_decision(@other_lesson))

    assert_equal [ [ @other_lesson.id, 0, nil ] ], Learning::LessonProgress.where(user_id: ANA).pluck(:lesson_id, :position_seconds, :completed_at)
    assert_equal @other_lesson, enrollment.resume_lesson
    assert_equal @other_lesson.id, Learning.continue_watching(ANA).lesson_id
    assert_equal :started, @course.remove_lesson(@other_lesson)
    assert_equal :archived, @course.archive_lesson(@other_lesson)
  end

  test "answering changes nothing for who already had progress" do
    enroll(ANA, @course)
    decision = add_decision(@lesson)
    Learning::LessonProgress.create!(user_id: ANA, lesson: @lesson, position_seconds: 42, completed_at: 1.day.ago, updated_at: 1.day.ago)

    assert_no_changes(-> { Learning::LessonProgress.sole.attributes }) { choose(ANA, decision) }
  end

  test "completing the lesson does not depend on its decisions" do
    enroll(ANA, @course)
    add_decision(@lesson)

    assert Learning::LessonProgress.complete(user_id: ANA, lesson: @lesson)
  end

  private
    # Quantas pessoas escolheram cada opção, na ordem delas, como esta pessoa vê.
    def counts_for(user_id, decision) = decision.division_for(user_id).then { |division| decision.options.map { division.count(it) } }
end
