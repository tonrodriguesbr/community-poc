module Community
  class Answer < ApplicationRecord
    include Written

    belongs_to :question

    after_commit { question.signal_change }

    # Grava a resposta ou, se a pessoa já publicou este texto nesta conversa, devolve a que existe. O
    # índice único resolve dois envios ao mesmo tempo. Com erro, devolve a resposta sem gravar.
    def self.publish(question:, user_id:, body:) = create_or_find_by(question:, user_id:, body:)

    def dom_id = "answer_#{id}"
  end
end
