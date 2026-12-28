# Cria conversas e respostas para os testes. As pessoas são só IDs: Community não guarda nada das contas.
module ConversationFactory
  ANA = 1
  BETO = 2

  private
    def publish(user_id: ANA, topic: "rails", body: "Como vocês fazem?") = Community::Question.publish(user_id:, topic:, body:)

    def reply(question, user_id: BETO, body: "Assim.") = Community::Answer.publish(question:, user_id:, body:)

    # Com a data pedida e sem passar por publish.
    def answer(question, user_id: BETO, body: "Assim.", **) = question.answers.create!(user_id:, body:, **)
end
