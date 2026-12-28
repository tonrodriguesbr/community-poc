require "test_helper"

# As conversas de demonstração, com o seed inteiro: elas usam as contas de Identity.
class Community::SeedsTest < ActiveSupport::TestCase
  FICTITIOUS = %w[
    marina.instrutora otavio.instrutor lia.instrutora
    bruna.membro caio.membro dalva.membro elias.membro fernanda.membro gil.membro helena.membro igor.membro
  ].map { "#{it}@example.com" }

  setup do
    travel_to Time.zone.local(2026, 12, 30, 10)
    seed
  end

  test "creates twelve conversations, with every topic, three unanswered and five solved" do
    assert_equal 12, Community::Question.count
    assert_equal Identity.topics.map(&:key).sort, Community::Question.distinct.pluck(:topic).sort
    assert_equal 3, Community::Question.unanswered.count
    assert_equal 5, Community::Question.where.not(accepted_answer_id: nil).count
  end

  test "everything happens in the two weeks before this one, and no answer comes before what it answers" do
    weeks = Time.zone.local(2026, 12, 14)...Time.zone.local(2026, 12, 28)

    [ Community::Question, Community::Answer ].each { assert it.pluck(:created_at).all? { |date| date.in?(weeks) } }
    Community::Question.find_each do |question|
      dates = [ question.created_at, *question.answers.order(:id).map(&:created_at) ]
      assert_equal dates.sort, dates
    end
  end

  test "only the fictitious accounts write" do
    accounts = FICTITIOUS.map { Identity.profile_by_email(it).id }
    writers = Community::Question.distinct.pluck(:user_id) | Community::Answer.distinct.pluck(:user_id)

    assert_empty writers - accounts
  end

  test "running again, this week or later, changes nothing" do
    Community::Answer.publish(question: Community::Question.unanswered.first, user_id: 1_000_000, body: "De uma pessoa real")
    before = snapshot

    seed
    assert_equal before, snapshot

    travel 1.week
    seed
    assert_equal before, snapshot
  end

  private
    def seed = load(Rails.root.join("db/seeds.rb"))

    def snapshot = [ Community::Question, Community::Answer ].map { |model| model.order(:id).map(&:attributes) }
end
