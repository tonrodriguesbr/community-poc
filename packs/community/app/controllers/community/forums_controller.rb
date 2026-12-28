module Community
  # As perguntas de todas as aulas de um curso, em um lugar só.
  class ForumsController < ApplicationController
    def show
      set_authors(*list.questions)
    end

    private
      def list = @list ||= QuestionList.of_course(params[:course_id], user_id: current_user_id, **list_filters)

      def refuse_access(error) = redirect_to_course(error.course_id)
  end
end
