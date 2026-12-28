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
    rescue ActiveRecord::RecordNotFound
      # Quem ensina removeu ou arquivou a aula com esta página aberta: ela fica, com o que a pessoa estiver escrevendo.
      raise unless request.format.turbo_stream?

      render :missing, status: :not_found
    end
  end
end
