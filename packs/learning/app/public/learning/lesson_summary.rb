module Learning
  # O que os outros módulos podem saber de uma aula. video é false na aula de texto.
  LessonSummary = Data.define(:id, :title, :course_id, :video)
end
