module Learning
  class DecisionOption < ApplicationRecord
    belongs_to :decision_point

    normalizes :body, with: TypedText

    validates :body, presence: true, length: { maximum: 120, message: "Cada opção pode ter no máximo 120 letras" }
    validates :position, presence: true
  end
end
