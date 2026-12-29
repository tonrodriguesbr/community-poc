module Learning
  # A aula onde a pessoa parou. position_seconds é nil na aula de texto e na que ela ainda não viu.
  # lesson_number é o lugar da aula no curso, a partir de 1. completed diz se cada aula do curso está
  # concluída, na ordem dele. As arquivadas não contam.
  ContinueWatching = Data.define(:course_title, :lesson_id, :lesson_title, :position_seconds, :lesson_number, :completed)

  class ContinueWatching
    # Acima disto, um segmento por aula ficaria pequeno demais para ler.
    MAX_SEGMENTS = 12

    def minute = position_seconds && Learning.minute(position_seconds)

    def lessons_count = completed.size

    def segmented? = lessons_count <= MAX_SEGMENTS

    # Quanto do curso está concluído, arredondado para baixo.
    def percent = completed.count(true) * 100 / lessons_count
  end
end
