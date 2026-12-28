class CreateLearningContent < ActiveRecord::Migration[8.1]
  def change
    create_table :learning_courses do |t|
      t.string :title, null: false
      t.text :description, null: false, default: ""
      t.string :status, null: false, default: "draft"

      t.timestamps
    end

    # user_id é de outro módulo: só o ID, sem chave estrangeira.
    create_table :learning_course_instructors do |t|
      t.references :course, null: false, index: false, foreign_key: { to_table: :learning_courses }
      t.bigint :user_id, null: false

      t.timestamps
      t.index %i[ course_id user_id ], unique: true
    end

    create_table :learning_sections do |t|
      t.references :course, null: false, foreign_key: { to_table: :learning_courses }
      t.string :title, null: false
      t.integer :position, null: false

      t.timestamps
    end

    create_table :learning_lessons do |t|
      t.references :section, null: false, foreign_key: { to_table: :learning_sections }
      t.string :title, null: false
      t.string :kind, null: false
      t.string :external_video_id
      t.string :external_video_author
      t.text :body
      t.integer :position, null: false

      t.timestamps

      t.check_constraint <<~SQL.squish, name: "learning_lessons_content_matches_kind"
        (kind = 'video' AND external_video_id IS NOT NULL AND external_video_author IS NOT NULL)
        OR (kind = 'text' AND body IS NOT NULL)
      SQL
    end
  end
end
