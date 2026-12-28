class AddLessonsToCommunityQuestions < ActiveRecord::Migration[8.1]
  def change
    # De Learning: só os IDs, sem chave estrangeira. course_id repete o curso da aula, que nunca muda.
    change_table :community_questions, bulk: true do |t|
      t.bigint :lesson_id
      t.bigint :course_id
      t.integer :video_second
      t.change_null :topic, true

      t.index :lesson_id
      t.index :course_id
      # Sem minuto também é um lugar: duas perguntas iguais sem minuto são a mesma.
      t.index "user_id, lesson_id, video_second, md5(body)", unique: true, nulls_not_distinct: true,
        where: "lesson_id IS NOT NULL", name: "index_community_questions_on_author_lesson_second_and_body"

      # Ou é uma conversa do espaço geral, ou é uma pergunta de aula.
      t.check_constraint <<~SQL.squish, name: "community_questions_place"
        (topic IS NOT NULL AND lesson_id IS NULL AND course_id IS NULL AND video_second IS NULL)
        OR (topic IS NULL AND lesson_id IS NOT NULL AND course_id IS NOT NULL
          AND (video_second IS NULL OR video_second BETWEEN 0 AND 86400))
      SQL
    end
  end
end
