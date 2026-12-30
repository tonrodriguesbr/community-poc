module Practice
  # Uma pista aberta antes de a pessoa ver o resultado. created_at dá a ordem.
  class ClueOpening < ApplicationRecord
    belongs_to :investigation
    belongs_to :clue
  end
end
