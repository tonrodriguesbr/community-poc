module Community
  class QuestionsController < ApplicationController
    before_action :set_question, only: %i[ show edit update delete destroy ]
    before_action(only: %i[ edit update delete destroy ]) { @question.require_author(current_user_id) }

    def index
      @authors = authors_of(*@list.questions)
    end

    def show
      set_page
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
      redirect_to questions_path(list_params), status: :see_other
    end

    private
      def set_question
        @question = Question.find(params[:id])
      end
  end
end
