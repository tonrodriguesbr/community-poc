module Community
  # As perguntas de uma aula, no bloco que a página dela abre. O vídeo está na mesma página, e por isso
  # nada aqui leva a pessoa para outra.
  class DiscussionsController < ApplicationController
    # A lista se busca sozinha, sem a pessoa fazer nada.
    without_session_renewal only: :show, if: -> { turbo_frame_request_id == lesson_list_block_id }
    prepend_before_action :keep_session_cookie, only: :show, if: :turbo_frame_request?

    # Quem ensina removeu ou arquivou a aula com a página aberta. O aviso entra no lugar das perguntas, e o texto fica.
    rescue_from ActiveRecord::RecordNotFound do |error|
      request.format.turbo_stream? ? show_notice("community/discussions/missing", status: :not_found) : raise(error)
    end

    before_action :set_lesson

    # Aberto direto, leva à aula.
    def show
      return redirect_to lesson_path(@lesson.id) unless in_lesson?

      set_authors(*list.questions)
      render :list if turbo_frame_request_id == lesson_list_block_id
    end

    def create
      @question = Question.ask(user_id: current_user_id, lesson_id: @lesson.id, body: text_param(:body),
        video_second: params[:video_second], external_video_id: text_param(:video_id))

      if @question.persisted?
        redirect_to question_path(@question), status: :see_other
      else
        set_authors(*list.questions)
        render :show, status: :unprocessable_content
      end
    end

    private
      def set_lesson
        @lesson = Learning.lessons([ params[:lesson_id] ]).first or raise ActiveRecord::RecordNotFound
      end

      def list = @list ||= QuestionList.of_lesson(@lesson, user_id: current_user_id, **list_filters)
  end
end
