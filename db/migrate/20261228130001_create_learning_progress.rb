class CreateLearningProgress < ActiveRecord::Migration[8.1]
  def change
    # user_id é de outro módulo: só o ID, sem chave estrangeira.
    create_table :learning_enrollments do |t|
      t.bigint :user_id, null: false
      t.references :course, null: false, foreign_key: { to_table: :learning_courses }
      t.datetime :completed_at

      t.timestamps
      t.index %i[ user_id course_id ], unique: true
    end

    create_table :learning_lesson_progresses do |t|
      t.bigint :user_id, null: false
      t.references :lesson, null: false, foreign_key: { to_table: :learning_lessons }
      t.integer :position_seconds, null: false, default: 0
      t.datetime :completed_at

      t.timestamps
      t.index %i[ user_id lesson_id ], unique: true
    end
  end
end
