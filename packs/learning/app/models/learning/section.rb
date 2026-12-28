module Learning
  # O "módulo" do curso, na tela. Module já é uma classe do Ruby.
  class Section < ApplicationRecord
    belongs_to :course
    has_many :lessons, -> { order(:position, :id) }, dependent: :destroy

    validates :title, :position, presence: true
  end
end
