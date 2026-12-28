module Learning
  class LessonsController < ApplicationController
    before_action :set_lesson, :require_access

    def show
      # Sem isto, voltar pelo navegador reabriria a aula no segundo antigo.
      no_store

      @enrolled = @course.enrollment_of(current_user_id).present?
      @position = LessonProgress.position_of(user_id: current_user_id, lesson: @lesson)
    end

    private
      def set_lesson
        @lesson = Lesson.find(params[:id])
        @course = @lesson.course
      end

      # Sem acesso, volta para a página do curso; se nem ela a pessoa pode ver, 404.
      def require_access
        return if Learning.course_accessible?(user_id: current_user_id, course_id: @course.id)

        redirect_to course_path(Course.visible_to(current_user_id).find(@course.id))
      end
  end
end
