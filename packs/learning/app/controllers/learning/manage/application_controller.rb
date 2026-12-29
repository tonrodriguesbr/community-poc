module Learning
  module Manage
    # A Gestão de cursos, do admin e de quem ensina. Para os outros, estes endereços não existem.
    class ApplicationController < Learning::ApplicationController
      # O que aparece aqui muda em outras telas, e quem saiu da conta não pode revê-lo pelo botão voltar.
      before_action :no_store
      before_action :require_manager

      rescue_from ActionController::InvalidAuthenticityToken, with: :refuse_token

      private
        def require_manager
          raise ActiveRecord::RecordNotFound unless Learning.manages_courses?(current_user_id)
        end

        def require_admin
          raise ActiveRecord::RecordNotFound unless Identity.admin?(current_user_id)
        end

        def manageable_courses = Course.manageable_by(current_user_id)

        def manageable_sections = Section.manageable_by(current_user_id)

        def manageable_lessons = Lesson.manageable_by(current_user_id)

        def manageable_decisions = DecisionPoint.manageable_by(current_user_id)

        # Quem ensina o curso, na ordem em que entrou na equipe.
        def instructors_of(course)
          Identity.profiles(course.instructor_ids).index_by(&:id).values_at(*course.instructor_ids).compact
        end

        # Um formulário do editor abre no bloco dele. Aberto direto, leva ao editor.
        def require_frame(course)
          redirect_to manage_course_path(course) unless turbo_frame_request?
        end

        # A resposta a um envio do editor: só os blocos que mudaram. O resto da página fica, com o que a
        # pessoa estiver escrevendo.
        def render_blocks(template = action_name, invalid: false)
          render template, formats: :turbo_stream, status: invalid ? :unprocessable_content : :ok
        end

        # Um campo de texto do formulário. Em outro formato, como uma lista ou um arquivo, não vale.
        def text_param(name) = params[name].then { it if it.is_a?(String) }
    end
  end
end
