module Community
  class ApplicationController < ::ApplicationController
    include Identity::Authentication

    # As conversas mudam o tempo todo, e quem saiu da conta não pode revê-las pelo botão voltar.
    before_action :no_store

    rescue_from ActionController::InvalidAuthenticityToken, with: :refuse_token

    rescue_from(NotAuthor) { head :forbidden }

    before_action :set_list
    helper_method :list_params

    private
      # O código que protege o formulário não vale mais, porque os cookies mudaram com a página aberta. Sem
      # sessão, é o mesmo caso de quem saiu da conta. Com ela, a página recebe um código novo e envia de
      # novo: levar a pessoa a outra tela apagaria o que ela escreveu.
      def refuse_token
        if authenticated? && request.format.turbo_stream?
          head :unprocessable_content, "X-CSRF-Token" => form_authenticity_token
        else
          redirect_to login_path
        end
      end

      def set_question
        @question = Question.find(params[:question_id])
      end

      # A conversa foi apagada com a página aberta. O aviso entra no lugar dela, e o que a pessoa está
      # escrevendo continua à vista: uma página de erro o levaria junto.
      def show_removed(error)
        raise error unless turbo_frame_request? || request.format.turbo_stream?

        # Um formulário do Turbo aceita os dois formatos, e o Rails escolheria a página inteira.
        render "community/questions/removed", formats: turbo_frame_request? ? :html : :turbo_stream, status: :not_found
      end

      # Um campo de texto do formulário. Em outro formato, como uma lista ou um arquivo, não vale.
      def text_param(name) = params[name].then { it if it.is_a?(String) }

      # Quem escreveu cada texto, por ID. Uma conta que não existe mais fica de fora.
      def authors_of(*texts) = Identity.profiles(texts.flatten.map(&:user_id).uniq).index_by(&:id)

      # O que a página de @question mostra: a lista e quem escreveu cada texto.
      def set_page
        @authors = authors_of(@question, *@question.answers, *@list.questions)
      end

      def set_list
        @list = QuestionList.new(topic: text_param(:assunto), unanswered: text_param(:sem_resposta), page: text_param(:pagina))
      end

      # Os filtros e a página da lista, para o próximo endereço continuar com eles.
      def list_params(topic: @list.topic, unanswered: @list.unanswered?, page: @list.requested_page)
        { assunto: topic, sem_resposta: ("1" if unanswered), pagina: (page if page > 1) }.compact
      end
  end
end
