module Practice
  class ApplicationController < ::ApplicationController
    include Identity::Authentication

    # Tudo aqui depende do que a pessoa já fez: o navegador não pode mostrar uma página antiga.
    before_action :no_store

    # Um envio de quem está escrevendo uma evidência não pode levar a outra página.
    rescue_from ActionController::InvalidAuthenticityToken, with: :refuse_token

    private
      # O caso de novo, com o erro e a causa que a pessoa marcou. Um envio do Turbo também recebe a página.
      def refuse
        @cause_id = params[:cause_id]
        render "practice/incidents/show", formats: :html, status: :unprocessable_content
      end
  end
end
