class AddVideoToCommunityQuestions < ActiveRecord::Migration[8.1]
  def up
    # De que vídeo é o minuto, porque a aula pode trocar de vídeo. Nulo com minuto é um vídeo desconhecido.
    add_column :community_questions, :external_video_id, :string
    # Até aqui nenhuma aula com progresso trocou de vídeo: vale o de hoje.
    Learning.lessons(question_lessons).each do |lesson|
      execute "UPDATE community_questions SET external_video_id = #{quote(lesson.external_video_id)} " \
        "WHERE lesson_id = #{lesson.id} AND video_second IS NOT NULL"
    end
    add_check_constraint :community_questions, "external_video_id IS NULL OR video_second IS NOT NULL",
      name: "community_questions_video_of_minute"

    # O mesmo minuto de outro vídeo é outro lugar.
    replace_index "user_id, lesson_id, external_video_id, video_second, md5(body)", name: "index_community_questions_on_author_place_and_body",
      old: "index_community_questions_on_author_lesson_second_and_body"
  end

  def down
    replace_index "user_id, lesson_id, video_second, md5(body)", name: "index_community_questions_on_author_lesson_second_and_body",
      old: "index_community_questions_on_author_place_and_body"
    remove_check_constraint :community_questions, name: "community_questions_video_of_minute"
    remove_column :community_questions, :external_video_id
  end

  private
    def question_lessons = select_values("SELECT DISTINCT lesson_id FROM community_questions WHERE video_second IS NOT NULL")

    def replace_index(columns, name:, old:)
      add_index :community_questions, columns, unique: true, nulls_not_distinct: true, where: "lesson_id IS NOT NULL", name: name
      remove_index :community_questions, name: old
    end
end
