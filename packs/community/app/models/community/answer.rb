module Community
  class Answer < ApplicationRecord
    include Written

    belongs_to :question

    # Grava a resposta ou, se a pessoa já publicou este texto nesta conversa, devolve a que existe. O
    # índice único resolve dois envios ao mesmo tempo. Com erro, devolve a resposta sem gravar.
    def self.publish(question:, user_id:, body:)
      question.require_access(user_id)
      create_or_find_by(question:, user_id:, body:)
    rescue ActiveRecord::InvalidForeignKey
      # A conversa foi apagada neste instante.
      raise ActiveRecord::RecordNotFound
    end

    # Trava a conversa antes da resposta, como quem apaga a conversa. Em ordens diferentes, as duas ações
    # ficariam uma à espera da outra.
    def remove(user_id:)
      transaction do
        Question.lock.find(question_id)
        super
      end
    end

    # Sem a conversa, quem procura a resposta também não a encontra mais.
    def require_access(user_id) = question&.require_access(user_id)

    def dom_id = "answer_#{id}"

    private
      # Sem a conversa, quem a apagou já avisou.
      def signal_change = question&.signal_change
  end
end
