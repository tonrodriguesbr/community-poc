module Community
  class QuestionsController < ApplicationController
    # Só para o que a pessoa envia. Um link para o que foi apagado é a página de não encontrado.
    rescue_from(ActiveRecord::RecordNotFound) { |error| request.format.turbo_stream? ? show_removed(error) : raise(error) }

    before_action :set_question, only: %i[ show edit update delete destroy ]
    before_action(only: %i[ edit update delete destroy ]) { @question.require_author(current_user_id) }

    def index
      @authors = authors_of(*list.questions)
    end

    def show
      # A tela do fórum do curso ainda não existe: fora da aula, a pergunta leva a ela.
      return redirect_to lesson_path(@question.lesson_id) unless @question.general? || in_lesson?

      set_page
      render "community/discussions/question" if in_lesson?
    end

    def new
      @question = Question.new
    end

    def create
      @question = Question.publish(user_id: current_user_id, topic: text_param(:topic), body: text_param(:body))

      if @question.persisted?
        redirect_to question_path(@question), status: :see_other
      else
        render :new, status: :unprocessable_content
      end
    end

    def edit
    end

    def update
      if @question.edit(user_id: current_user_id, topic: text_param(:topic), body: text_param(:body))
        redirect_to question_path(@question, list_params), status: :see_other
      else
        render :edit, status: :unprocessable_content
      end
    end

    # A confirmação. Só destroy apaga.
    def delete
      @authors = authors_of(@question)
    end

    def destroy
      @question.remove(user_id: current_user_id)
      redirect_to list_path, status: :see_other
    end

    private
      def set_question
        @question = Question.find_for(current_user_id, params[:id])
      end

      # Só abrir a conversa leva à página do curso. O resto é recusado.
      def refuse_access(error)
        action_name == "show" && !turbo_frame_request? ? redirect_to_course(error.course_id) : super
      end
  end
end
