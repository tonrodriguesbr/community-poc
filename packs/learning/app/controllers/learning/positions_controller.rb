module Learning
  # Recebe do player em que segundo a pessoa está.
  class PositionsController < ApplicationController
    prepend_before_action :keep_session_cookie
    rescue_from ActionController::InvalidAuthenticityToken, with: :refuse_token

    def update
      lesson = Lesson.find(params[:lesson_id])

      case LessonProgress.record_position(user_id: current_user_id, lesson:,
             seconds: params[:position_seconds], from: params[:from_seconds], video_id: params[:video_id])
      when :saved then head :no_content
      when :forbidden then head :forbidden
      when :invalid then head :unprocessable_content
      when :video_changed then head :precondition_failed
      when :stale
        render json: { position_seconds: LessonProgress.position_of(user_id: current_user_id, lesson:) }, status: :conflict
      end
    end
  end
end
