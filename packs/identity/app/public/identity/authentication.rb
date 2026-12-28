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
  end
end
