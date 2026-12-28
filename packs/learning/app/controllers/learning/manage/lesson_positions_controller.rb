module Learning
  module Manage
    # O lugar de uma aula no curso. A resposta traz sempre a ordem atual, também quando nada foi movido.
    class LessonPositionsController < ApplicationController
      def update
        lesson = manageable_lessons.find(params[:lesson_id])
        @course = lesson.course
        result = @course.move_lesson(lesson, section_id: text_param(:section_id), before: text_param(:before_id))
        render_blocks "learning/manage/sections/order", invalid: result != :moved
      end
    end
  end
end
