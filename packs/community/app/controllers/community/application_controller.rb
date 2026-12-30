module Community
  class ApplicationController < ::ApplicationController
    include Identity::Authentication

    # O bloco da discussão na página da aula. Os que ficam dentro dele começam com o mesmo nome, e é por
    # ele que se sabe que um pedido veio de lá.
    LESSON_FRAME = "lesson_discussion"

    # As conversas mudam o tempo todo, e quem saiu da conta não pode revê-las pelo botão voltar.
    before_action :no_store

    rescue_from ActionController::InvalidAuthenticityToken, with: :refuse_token

    rescue_from(NotAuthor) { head :forbidden }
    rescue_from NoAccess, with: :refuse_access

    helper_method :list, :list_params, :list_path, :in_lesson?, :lesson_of, :course,
      :conversation_block_id, :answers_block_id, :lesson_list_block_id

    private
      def in_lesson? = turbo_frame_request_id.to_s.start_with?(LESSON_FRAME)

      def set_question
        @question = Question.find_for(current_user_id, params[:question_id])
      end

      # Na aula, a mesma conversa tem outro ID: o servidor precisa saber de onde veio a atualização.
      def conversation_block_id(question = @question || Question.new(id: params[:question_id] || params[:id]))
        in_lesson? ? "#{LESSON_FRAME}_#{question.block_id}" : question.block_id
      end

      # As respostas ficam em outro bloco: o formulário vem entre elas e a conversa.
      def answers_block_id(...) = "#{conversation_block_id(...)}_answers"

      def lesson_list_block_id = "#{LESSON_FRAME}_questions"

      # A conversa foi apagada com a página aberta. O aviso entra no lugar dela, e o que a pessoa está
      # escrevendo continua à vista: uma página de erro o levaria junto.
      def show_removed(error)
        raise error unless turbo_frame_request? || request.format.turbo_stream?

        @removed_answer = error.model == Answer.name
        show_notice "community/questions/removed", status: :not_found
      end

      # Sem acesso ao curso, nada da pergunta aparece. Quem abre a conversa vai para a página do curso, se
      # puder vê-la. Com a discussão aberta, o aviso entra no lugar das perguntas e das respostas.
      def refuse_access(error)
        if turbo_frame_request? || request.format.turbo_stream?
          show_notice "community/questions/refused", status: :forbidden
        else
          head :forbidden
        end
      end

      def redirect_to_course(course_id)
        raise ActiveRecord::RecordNotFound unless Learning.courses([ course_id ]).first&.published

        redirect_to course_path(course_id)
      end

      # Um pedido de bloco recebe o bloco; um envio, a troca dele. Um formulário do Turbo aceita os dois
      # formatos, e o Rails escolheria a página inteira.
      def show_notice(template, status:)
        render template, formats: request.format.turbo_stream? ? :turbo_stream : :html, status:
      end

      # Um campo de texto do formulário. Em outro formato, como uma lista ou um arquivo, não vale.
      def text_param(name) = params[name].then { it if it.is_a?(String) }

      # Quem escreveu cada texto da página e de que aula é cada pergunta, por ID. Uma conta ou uma aula que não
      # existe mais fica de fora.
      def set_authors(*texts)
        @authors = Identity.profiles(texts.map(&:user_id).uniq).index_by(&:id)

        lesson_ids = texts.grep(Question).filter_map(&:lesson_id).uniq
        @lessons = lesson_ids.any? ? Learning.lessons(lesson_ids).index_by(&:id) : {}
      end

      def lesson_of(question) = @lessons[question.lesson_id]

      # O curso do fórum em que a pessoa está.
      def course = @course ||= Learning.courses([ list.course_id ]).first

      # O que a página de @question mostra: quem escreveu cada texto.
      def set_page = set_authors(@question, *@question.answers)

      # A lista a que a conversa pertence: a do espaço geral ou a do fórum do curso.
      def list
        @list ||= if @question&.course_id
          QuestionList.of_course(@question.course_id, user_id: current_user_id, **list_filters)
        else
          QuestionList.new(**list_filters)
        end
      end

      def list_filters = { topic: text_param(:assunto), unanswered: text_param(:sem_resposta), page: text_param(:pagina) }

      # Os filtros e a página da lista, para o próximo endereço continuar com eles.
      def list_params(topic: list.topic, unanswered: list.unanswered?, page: list.requested_page)
        { assunto: topic, sem_resposta: ("1" if unanswered), pagina: (page if page > 1) }.compact
      end

      def list_path(**changes)
        if in_lesson? && lesson_id = @question&.lesson_id || list.lesson_id
          lesson_discussion_path(lesson_id, list_params(**changes))
        elsif list.course_id
          course_forum_path(list.course_id, list_params(**changes))
        else
          questions_path(list_params(**changes))
        end
      end
  end
end
