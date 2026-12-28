class CreateCommunityConversations < ActiveRecord::Migration[8.1]
  def change
    # user_id é de outro módulo: só o ID, sem chave estrangeira. topic guarda a key de Identity.topics.
    create_table :community_questions do |t|
      t.bigint :user_id, null: false
      t.string :topic, null: false
      t.text :body, null: false
      t.datetime :edited_at

      t.timestamps
      # O texto inteiro não cabe em um índice; o md5 dele, sim.
      t.index "user_id, topic, md5(body)", unique: true, name: "index_community_questions_on_author_topic_and_body"
    end

    create_table :community_answers do |t|
      t.references :question, null: false, index: false, foreign_key: { to_table: :community_questions, on_delete: :cascade }
      t.bigint :user_id, null: false
      t.text :body, null: false
      t.datetime :edited_at

      t.timestamps
      t.index "question_id, user_id, md5(body)", unique: true, name: "index_community_answers_on_question_author_and_body"
    end

    # Só depois da outra tabela: cada uma aponta para a outra.
    add_reference :community_questions, :accepted_answer, foreign_key: { to_table: :community_answers, on_delete: :nullify }
  end
end
