module Community
  # As perguntas de uma aula, no bloco que a página dela abre. O vídeo está na mesma página, e por isso
  # nada aqui leva a pessoa para outra.
  class DiscussionsController < ApplicationController
    # A lista se busca sozinha, sem a pessoa fazer nada.
    without_session_renewal only: :show, if: -> { turbo_frame_request_id == lesson_list_block_id }
    prepend_before_action :keep_session_cookie, only: :show, if: :turbo_frame_request?

    before_action :set_lesson

    # Aberto direto, leva à aula.
    def show
      return redirect_to lesson_path(@lesson.id) unless in_lesson?

      list
      set_authors
      render :list if turbo_frame_request_id == lesson_list_block_id
    end

    def create
      @question = Question.ask(user_id: current_user_id, lesson_id: @lesson.id, body: text_param(:body), video_second: params[:video_second])

      if @question.persisted?
        redirect_to question_path(@question), status: :see_other
      else
        set_authors
        render :show, status: :unprocessable_content
      end
    end

    private
      def set_lesson
        @lesson = Learning.lessons([ params[:lesson_id] ]).first or raise ActiveRecord::RecordNotFound
      end

      def list = @list ||= QuestionList.of_lesson(@lesson, user_id: current_user_id, **list_filters)

      def set_authors
        @authors = authors_of(*list.questions)
      end
  end
end
