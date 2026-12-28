module Practice
  # Uma pista aberta antes do diagnóstico. created_at dá a ordem.
  class ClueOpening < ApplicationRecord
    belongs_to :investigation
    belongs_to :clue
  end
end
