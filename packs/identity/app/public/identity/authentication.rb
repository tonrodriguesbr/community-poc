module Identity
  # Contrato que todo módulo inclui na base dos seus controllers. Exige login em todas as
  # ações; allow_unauthenticated_access abre as exceções.
  module Authentication
    extend ActiveSupport::Concern

    included do
      before_action :require_authentication
      helper_method :authenticated?, :current_profile
    end

    class_methods do
      def allow_unauthenticated_access(**options)
        skip_before_action :require_authentication, **options
      end

      # Para ações que a página pede sozinha: exigem login, mas não contam como uso da sessão.
      def without_session_renewal(**options)
        prepend_before_action(-> { @renew_session = false }, **options)
      end
    end

    private
      def authenticated? = current_session.present?

      def current_user_id = current_session&.user_id

      def current_profile = current_session&.profile

      def current_session
        return @current_session if defined?(@current_session)

        @current_session = Session.resume(cookies.signed[:session_id], renew: @renew_session != false)
      end

      def require_authentication
        return if authenticated?

        session[:return_to] = ReturnPath.for(request.fullpath) if ReturnPath.navigation?(request)
        redirect_to login_path
      end

      # Para rescue_from ActionController::InvalidAuthenticityToken, nas páginas com identity--session. O
      # código que protege o formulário não vale mais, porque os cookies mudaram com a página aberta. Sem
      # sessão, é o mesmo caso de quem saiu da conta. Com ela, a página recebe um código novo e envia de
      # novo: levar a pessoa a outra tela apagaria o que ela escreveu.
      def refuse_token
        return redirect_to login_path unless authenticated? && request.format.turbo_stream?

        # O código novo fica no cookie, também nas ações que não o tocam.
        request.session_options[:skip] = false
        head :unprocessable_content, "X-CSRF-Token" => form_authenticity_token
      end

      # Para pedidos que correm junto com a troca de página. Se a resposta deles chegasse por último, o
      # cookie dela apagaria o endereço guardado para depois do login.
      def keep_session_cookie
        request.session_options[:skip] = true
      end
  end
end
