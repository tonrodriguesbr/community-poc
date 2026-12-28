module Learning
  # A aula onde a pessoa parou. position_seconds é nil na aula de texto e na que ela ainda não viu.
  ContinueWatching = Data.define(:course_title, :lesson_id, :lesson_title, :position_seconds) do
    def minute = position_seconds && Learning.minute(position_seconds)
  end
end
