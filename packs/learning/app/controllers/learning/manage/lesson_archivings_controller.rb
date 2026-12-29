module Learning
  module Manage
    # Uma aula fora do curso, com o histórico guardado, ou de volta a ele.
    class LessonArchivingsController < ApplicationController
      before_action :set_lesson

      def create
        @result = @course.archive_lesson(@lesson)
        render_blocks :show, invalid: @result != :archived
      end

      def destroy
        @result = @course.restore_lesson(@lesson)
        render_blocks :show
      end

      private
        def set_lesson
          @lesson = manageable_lessons.find(params[:lesson_id])
          @course = @lesson.course
        end
    end
  end
end
