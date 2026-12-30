# O que uma pessoa diz que uma pista mostra sobre uma causa.
class CreatePracticeEvidences < ActiveRecord::Migration[8.1]
  def change
    create_table :practice_evidences do |t|
      t.references :investigation, null: false, index: false, foreign_key: { to_table: :practice_investigations }
      t.references :clue, null: false, foreign_key: { to_table: :practice_clues }
      t.references :cause, null: false, foreign_key: { to_table: :practice_causes }
      t.string :stance, null: false
      t.text :body, null: false

      t.timestamps
      t.index %i[ investigation_id clue_id cause_id ], unique: true

      t.check_constraint "stance IN ('points_to', 'rules_out')", name: "practice_evidences_known_stance"
    end
  end
end
