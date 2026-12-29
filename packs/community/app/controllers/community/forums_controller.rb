module Community
  # As perguntas de todas as aulas de um curso, em um lugar só, e os blocos delas nas telas de Learning.
  class ForumsController < ApplicationController
    BLOCKS = %i[ highlights waiting unanswered ]

    # A página do curso, o catálogo e a Gestão pedem os blocos sozinhos, sem a pessoa fazer nada.
    without_session_renewal only: BLOCKS
    prepend_before_action :keep_session_cookie, only: BLOCKS, if: :turbo_frame_request?

    def show
      set_authors(*list.questions)
    end

    def highlights
      @questions = list.highlights
      open_forum or set_authors(*@questions)
    end

    def waiting
      @people = list.people_waiting(except: current_user_id)
      open_forum
    end

    def unanswered
      @count = list.unanswered_count
      open_forum
    end

    private
      def list = @list ||= QuestionList.of_course(params[:course_id], user_id: current_user_id, **list_filters)

      # Um bloco aberto direto leva ao fórum.
      def open_forum = (redirect_to course_forum_path(list.course_id) unless turbo_frame_request?)

      def refuse_access(error)
        action_name == "show" ? redirect_to_course(error.course_id) : head(:forbidden)
      end
  end
end
