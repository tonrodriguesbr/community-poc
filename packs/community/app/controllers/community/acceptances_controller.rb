module Community
  # A resposta que resolveu a conversa.
  class AcceptancesController < ApplicationController
    rescue_from ActiveRecord::RecordNotFound, with: :show_removed

    before_action :set_question

    def update
      @question.accept(text_param(:answer_id), user_id: current_user_id)
      @toggled = @question.accepted_answer
      show_changes
    rescue ActiveRecord::RecordNotFound
      # A resposta foi apagada, e a página ainda a mostrava. Uma página de erro no lugar dela levaria
      # junto o que a pessoa está escrevendo.
      raise unless request.format.turbo_stream?

      @question.reload
      show_changes status: :not_found
    end

    def destroy
      @toggled = @question.accepted_answer
      @question.undo_acceptance(user_id: current_user_id)
      show_changes
    end

    private
      def show_changes(status: :ok)
        set_page

        respond_to do |format|
          format.html { redirect_to question_path(@question, list_params), status: :see_other }
          format.turbo_stream { render "community/questions/changes", status: }
        end
      end
  end
end
