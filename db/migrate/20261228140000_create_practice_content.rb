class CreatePracticeContent < ActiveRecord::Migration[8.1]
  def change
    # course_id é de outro módulo: só o ID, sem chave estrangeira.
    create_table :practice_incidents do |t|
      t.string :title, null: false
      t.text :situation, null: false
      t.text :explanation, null: false
      t.date :published_on, null: false, index: { unique: true }
      t.bigint :course_id

      t.timestamps

      t.check_constraint "EXTRACT(ISODOW FROM published_on) = 1", name: "practice_incidents_published_on_monday"
    end

    create_table :practice_clues do |t|
      t.references :incident, null: false, foreign_key: { to_table: :practice_incidents }
      t.string :kind, null: false
      t.string :title, null: false
      t.text :body, null: false
      t.integer :position, null: false

      t.timestamps
    end

    create_table :practice_causes do |t|
      t.references :incident, null: false, foreign_key: { to_table: :practice_incidents }
      t.string :description, null: false
      t.boolean :actual, null: false, default: false
      t.integer :position, null: false

      t.timestamps
      t.index :incident_id, unique: true, where: "actual", name: "index_practice_causes_on_actual"
    end
  end
end
