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

        # Um campo de texto do formulário. Em outro formato, como uma lista ou um arquivo, não vale.
        def text_param(name) = params[name].then { it if it.is_a?(String) }
    end
  end
end
