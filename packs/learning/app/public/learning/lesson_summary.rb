module Learning
  # O que os outros módulos podem saber de uma aula. Na aula de texto, video é false, e external_video_id, nulo.
  LessonSummary = Data.define(:id, :title, :course_id, :video, :external_video_id)
end
