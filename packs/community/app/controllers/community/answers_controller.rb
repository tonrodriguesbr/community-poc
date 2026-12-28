module Community
  class AnswersController < ApplicationController
    # A página da conversa busca o bloco sozinha, sem a pessoa fazer nada.
    without_session_renewal only: :index
    prepend_before_action :keep_session_cookie, only: :index, if: :turbo_frame_request?

    rescue_from(ActiveRecord::RecordNotFound) { |error| action_name.in?(%w[ index create ]) ? show_removed(error) : raise(error) }

    before_action :set_question
    before_action :set_own_answer, only: %i[ edit update delete destroy ]

    # Só o bloco com a conversa e as respostas. Aberto direto, leva à página inteira.
    def index
      return redirect_to question_path(@question, list_params) unless turbo_frame_request?

      @authors = authors_of(@question, *@question.answers)
    end

    def create
      @answer = Answer.publish(question: @question, user_id: current_user_id, body: text_param(:body))
      set_page if @answer.persisted? || !request.format.turbo_stream?

      respond_to do |format|
        if @answer.persisted?
          format.html { redirect_to question_path(@question, anchor: @answer.dom_id, **list_params), status: :see_other }
          format.turbo_stream
        else
          format.html { render "community/questions/show", status: :unprocessable_content }
          format.turbo_stream { render :refused, status: :unprocessable_content }
        end
      end
    end

    def edit
    end

    def update
      if @answer.edit(user_id: current_user_id, body: text_param(:body))
        # O Turbo perde a âncora de um redirecionamento, e a página leva o foco à resposta.
        redirect_to question_path(@question, anchor: @answer.dom_id, **list_params), status: :see_other, flash: { focus: @answer.dom_id }
      else
        render :edit, status: :unprocessable_content
      end
    end

    # A confirmação. Só destroy apaga.
    def delete
      @authors = authors_of(@answer)
    end

    def destroy
      @answer.remove(user_id: current_user_id)
      redirect_to question_path(@question, list_params), status: :see_other
    end

    private
      def set_own_answer
        @answer = @question.answers.find(params[:id])
        @answer.require_author(current_user_id)
      end

      # O pedido automático pode correr junto com outra página. Se a resposta dele chegasse por último,
      # o cookie dela apagaria o endereço guardado para depois do login.
      def keep_session_cookie
        request.session_options[:skip] = true
      end
  end
end
