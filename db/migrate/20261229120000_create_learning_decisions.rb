class CreateLearningDecisions < ActiveRecord::Migration[8.1]
  def change
    create_table :learning_decision_points do |t|
      t.references :lesson, null: false, foreign_key: { to_table: :learning_lessons }
      # De que vídeo é a decisão, porque a aula pode trocar de vídeo.
      t.string :external_video_id, null: false
      t.integer :video_second, null: false
      t.text :question, null: false
      t.datetime :archived_at
      t.uuid :submission_token

      t.timestamps
      t.index :submission_token, unique: true
      # Uma decisão arquivada, ou de outro vídeo, não ocupa o segundo.
      t.index %i[ lesson_id external_video_id video_second ], unique: true, where: "archived_at IS NULL",
        name: "index_learning_decision_points_on_place"
    end

    create_table :learning_decision_options do |t|
      t.references :decision_point, null: false, foreign_key: { to_table: :learning_decision_points }
      t.string :body, null: false
      t.integer :position, null: false

      t.timestamps
    end

    # user_id é de outro módulo: só o ID, sem chave estrangeira. Sem cascata: uma resposta impede de apagar a
    # decisão e a opção dela.
    create_table :learning_decision_answers do |t|
      t.references :decision_point, null: false, foreign_key: { to_table: :learning_decision_points }, index: false
      t.references :decision_option, null: false, foreign_key: { to_table: :learning_decision_options }
      t.bigint :user_id, null: false

      t.timestamps
      t.index %i[ decision_point_id user_id ], unique: true
    end
  end
end
