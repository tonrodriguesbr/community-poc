module Community
  class AnswersController < ApplicationController
    # A página da conversa busca o bloco sozinha, sem a pessoa fazer nada.
    without_session_renewal only: :index
    prepend_before_action :keep_session_cookie, only: :index, if: :turbo_frame_request?

    before_action :set_question

    # Só o bloco com a conversa e as respostas. Aberto direto, leva à página inteira.
    def index
      return redirect_to question_path(@question) unless turbo_frame_request?

      @authors = authors_of(@question, *@question.answers)
    end

    def create
      @answer = Answer.publish(question: @question, user_id: current_user_id, body: text_param(:body))
      set_page if @answer.persisted? || !request.format.turbo_stream?

      respond_to do |format|
        if @answer.persisted?
          format.html { redirect_to question_path(@question, anchor: @answer.dom_id), status: :see_other }
          format.turbo_stream
        else
          format.html { render "community/questions/show", status: :unprocessable_content }
          format.turbo_stream { render :refused, status: :unprocessable_content }
        end
      end
    end

    private
      # O pedido automático pode correr junto com outra página. Se a resposta dele chegasse por último,
      # o cookie dela apagaria o endereço guardado para depois do login.
      def keep_session_cookie
        request.session_options[:skip] = true
      end

      def set_question
        @question = Question.find(params[:question_id])
      end
  end
end
