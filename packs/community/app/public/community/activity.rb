module Community
  # Uma conversa em que a pessoa participou em um dia. kind é :answered_question, quando ela respondeu à de
  # outra pessoa, ou :asked_question, quando a abriu. excerpt é o começo do texto da conversa.
  Activity = Data.define(:kind, :question_id, :excerpt)
end
