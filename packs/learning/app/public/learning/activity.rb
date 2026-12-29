module Learning
  # Algo que a pessoa terminou em uma aula. kind é :completed_lesson ou :answered_decision, e title, o nome
  # da aula. video_second é o da decisão, ou nil se ela saiu da aula ou é de um vídeo que a aula não tem mais.
  # Uma aula arquivada (archived) não abre mais.
  Activity = Data.define(:kind, :lesson_id, :title, :video_second, :archived) do
    def minute = video_second && Learning.minute(video_second)
  end
end
