module Learning
  class ApplicationController < ::ApplicationController
    include Identity::Authentication

    private
      # Para os envios do player, que correm junto com a troca de página. Se a resposta deles
      # chegasse por último, o cookie dela apagaria o endereço guardado para depois do login.
      def keep_session_cookie
        request.session_options[:skip] = true
      end
  end
end
