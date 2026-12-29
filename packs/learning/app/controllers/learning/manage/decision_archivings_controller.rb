module Learning
  module Manage
    # Uma decisão fora da aula, com as respostas guardadas.
    class DecisionArchivingsController < ApplicationController
      def create
        @decision = manageable_decisions.find(params[:decision_id])
        @lesson = @decision.lesson
        @result = @decision.archive
        render_blocks "learning/manage/decisions/leave", invalid: @result == :not_answered
      end
    end
  end
end
