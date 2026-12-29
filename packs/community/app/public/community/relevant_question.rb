module Community
  # Uma conversa para a página inicial. excerpt é o começo do texto, origin, o nome do assunto ou do
  # curso, e answers_count, quantas respostas ela tem. reason diz por que ela interessa à pessoa:
  # :answered_you, :current_lesson, :can_help, :wants_to_learn, :unanswered ou :recent. :can_help vem do
  # que só a própria pessoa pode ver.
  RelevantQuestion = Data.define(:id, :excerpt, :origin, :answers_count, :reason)
end
