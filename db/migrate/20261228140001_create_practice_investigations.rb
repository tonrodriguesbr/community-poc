class CreatePracticeInvestigations < ActiveRecord::Migration[8.1]
  def change
    # user_id é de outro módulo: só o ID, sem chave estrangeira.
    create_table :practice_investigations do |t|
      t.references :incident, null: false, index: false, foreign_key: { to_table: :practice_incidents }
      t.bigint :user_id, null: false
      t.references :cause, foreign_key: { to_table: :practice_causes }
      t.datetime :diagnosed_at

      t.timestamps
      t.index %i[ incident_id user_id ], unique: true

      t.check_constraint "(cause_id IS NULL) = (diagnosed_at IS NULL)", name: "practice_investigations_diagnosis_complete"
    end

    create_table :practice_clue_openings do |t|
      t.references :investigation, null: false, index: false, foreign_key: { to_table: :practice_investigations }
      t.references :clue, null: false, foreign_key: { to_table: :practice_clues }

      t.timestamps
      t.index %i[ investigation_id clue_id ], unique: true
    end
  end
end
