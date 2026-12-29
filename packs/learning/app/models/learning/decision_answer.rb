module Learning
  # O que uma pessoa escolheu em uma decisão. Uma vez só: o índice único não deixa trocar depois de ver a divisão.
  class DecisionAnswer < ApplicationRecord
    belongs_to :decision_point
    belongs_to :decision_option

    validates :user_id, presence: true
  end
end
