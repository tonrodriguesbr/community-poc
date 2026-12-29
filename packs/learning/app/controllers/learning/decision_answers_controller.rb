module Learning
  # A escolha de um aluno em uma decisão. A resposta troca só o bloco dela: o vídeo e o resto da página ficam.
  class DecisionAnswersController < ApplicationController
    rescue_from ActionController::InvalidAuthenticityToken, with: :refuse_token

    def create
      @decision = DecisionPoint.find(params[:decision_id])
      @result = @decision.answer(user_id: current_user_id, option_id: params[:option_id], seen: params[:seen])
      return head :forbidden if @result == :forbidden

      respond_to do |format|
        format.html { redirect_to lesson_path(@decision.lesson, anchor: "decision_#{@decision.id}"), status: :see_other }
        format.turbo_stream { render status: @result == :answered ? :ok : :unprocessable_content }
      end
    rescue ActiveRecord::RecordNotFound
      # Quem ensina a tirou da aula com esta página aberta.
      raise unless request.format.turbo_stream?

      render :missing, status: :not_found
    end
  end
end
