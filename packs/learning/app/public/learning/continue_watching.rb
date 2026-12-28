module Learning
  # A aula onde a pessoa parou. position_seconds é nil na aula de texto e na que ela ainda não viu.
  ContinueWatching = Data.define(:course_title, :lesson_id, :lesson_title, :position_seconds) do
    # Como no player: 12:34, ou 1:02:30 a partir de uma hora.
    def minute
      return unless position_seconds

      hours, rest = position_seconds.divmod(3600)
      minutes, seconds = rest.divmod(60)
      hours.zero? ? format("%d:%02d", minutes, seconds) : format("%d:%02d:%02d", hours, minutes, seconds)
    end
  end
end
