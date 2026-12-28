module Learning
  class LessonsController < ApplicationController
    before_action :set_lesson, :require_access
    before_action(only: :show) { render :archived, status: :not_found if @lesson.archived? }

    def show
      # Sem isto, voltar pelo navegador reabriria a aula no segundo antigo.
      no_store

      @enrollment = @course.enrollment_of(current_user_id)
      @position = LessonProgress.position_of(user_id: current_user_id, lesson: @lesson)
      # Quem vem de uma pergunta começa no trecho dela. O ponto salvo só muda quando o vídeo tocar.
      @asked = LessonProgress.parse_position(params[:segundo])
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
