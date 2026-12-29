# Cria conversas e respostas para os testes. As pessoas são só IDs: Community não guarda nada das contas.
module ConversationFactory
  ANA = 1
  BETO = 2

  private
    def publish(user_id: ANA, topic: "rails", body: "Como vocês fazem?") = Community::Question.publish(user_id:, topic:, body:)

    # Com um minuto, é o do vídeo que a aula tem agora.
    def ask(user_id: ANA, lesson_id: 7, body: "Não entendi.", video_second: nil, external_video_id: video_of(lesson_id), **)
      Community::Question.ask(user_id:, lesson_id:, body:, video_second:, external_video_id:, **)
    end

    def video_of(lesson_id) = Learning.lessons([ lesson_id ]).first&.external_video_id

    def reply(question, user_id: BETO, body: "Assim.") = Community::Answer.publish(question:, user_id:, body:)

    # Com a data pedida e sem passar por publish.
    def answer(question, user_id: BETO, body: "Assim.", **) = question.answers.create!(user_id:, body:, **)
end
