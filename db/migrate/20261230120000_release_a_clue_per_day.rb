# A posição da pista passa a ser o dia dela, de segunda (1) a sexta (5).
class ReleaseACluePerDay < ActiveRecord::Migration[8.1]
  def change
    add_check_constraint :practice_clues, "position BETWEEN 1 AND 5", name: "practice_clues_position_is_a_weekday"
    add_index :practice_clues, %i[ incident_id position ], unique: true
    # O índice novo começa pela mesma coluna.
    remove_index :practice_clues, :incident_id
  end
end
