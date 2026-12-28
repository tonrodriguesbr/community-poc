module Learning
  # Conclui a aula, pelo botão ou porque o vídeo terminou (ended).
  class CompletionsController < ApplicationController
    prepend_before_action :keep_session_cookie
    rescue_from ActionController::InvalidAuthenticityToken, with: :refuse_token

    def create
      @lesson = Lesson.find(params[:lesson_id])
      completed = LessonProgress.complete(user_id: current_user_id, lesson: @lesson, ended: params[:ended] == "1")
      return head :forbidden unless completed

      respond_to do |format|
        format.html { redirect_to lesson_path(@lesson), status: :see_other }
        format.turbo_stream { @enrollment = @lesson.course.enrollment_of(current_user_id) }
      end
    end
  end
end
