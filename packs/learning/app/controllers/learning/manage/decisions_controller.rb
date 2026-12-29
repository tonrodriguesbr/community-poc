module Learning
  module Manage
    # As decisões no vídeo de uma aula, no bloco dela no editor.
    class DecisionsController < ApplicationController
      before_action :set_lesson, only: %i[ index new create ]
      # Uma que já saiu da aula não abre mais; quem estava com ela aberta fica sabendo ao enviar.
      before_action(only: %i[ edit remove ]) { set_decision manageable_decisions.active }
      before_action(only: %i[ update destroy ]) { set_decision manageable_decisions }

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

      def edit
        require_frame @lesson.course
      end

      def update
        @decision.revise(**content)
        render_blocks invalid: @decision.errors.any?
      end

      def remove
        require_frame @lesson.course
      end

      def destroy
        @result = @decision.remove
        render_blocks :leave, invalid: @result == :answered
      end

      private
        # Uma aula de texto ou arquivada não tem decisões.
        def set_lesson
          @lesson = manageable_lessons.active.video.find(params[:lesson_id])
        end

        def set_decision(decisions)
          @decision = decisions.find(params[:id])
          @lesson = @decision.lesson
        end

        # Com respostas, o formulário só tem o minuto.
        def content
          { minute: text_param(:minute), question: text_param(:question), options: params[:options]&.then { Array(it).grep(String) } }
        end
    end
  end
end
