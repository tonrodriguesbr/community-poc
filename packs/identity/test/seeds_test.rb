require "test_helper"

# As contas de demonstração.
class Identity::SeedsTest < ActiveSupport::TestCase
  setup { seed }

  test "every fictitious account tells what it does" do
    assert_equal 11, Identity::User.count
    assert_empty Identity::User.where(headline: nil)
  end

  test "nobody is an admin" do
    assert_equal [ "member" ], Identity::User.distinct.pluck(:role)
  end

  test "fills only what is empty, and only in the fictitious accounts" do
    edited, emptied = Identity::User.order(:id).first(2)
    edited.update!(headline: "Escrito depois")
    emptied.update!(headline: nil)
    real = Identity::User.create!(name: "Ana", email: "ana@example.com", password: "senha-de-teste-1")

    seed
    assert_equal "Escrito depois", edited.reload.headline
    assert emptied.reload.headline
    assert_nil real.reload.headline
    assert_equal 12, Identity::User.count
  end

  private
    def seed = load(Rails.root.join("packs/identity/db/seeds.rb"))
end
