module Learning
  module Manage
    # As decisões no vídeo de uma aula, no bloco dela no editor.
    class DecisionsController < ApplicationController
      before_action :set_lesson, only: %i[ index new create ]

      def index
        require_frame @lesson.course
      end

      def new
        require_frame @lesson.course
        @decision = DecisionPoint.for_form
      end

      def create
        @decision = @lesson.add_decision(token: params[:submission_token], video_id: text_param(:video_id), **content)
        render_blocks invalid: @decision.errors.any?
      end

      private
        # Uma aula de texto ou arquivada não tem decisões.
        def set_lesson
          @lesson = manageable_lessons.active.video.find(params[:lesson_id])
        end

        def content = { minute: text_param(:minute), question: text_param(:question), options: Array(params[:options]).grep(String) }
    end
  end
end
