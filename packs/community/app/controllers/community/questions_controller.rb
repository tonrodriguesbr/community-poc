module Community
  class QuestionsController < ApplicationController
    def index
      set_list
      @authors = authors_of(*@questions)
    end

    def show
      @question = Question.find(params[:id])
      set_list
      @authors = authors_of(@question, *@questions)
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

    private
      def set_list
        @questions = Question.by_activity
      end
  end
end
