module Identity
  class ApplicationController < ::ApplicationController
    ATTEMPTS = { to: 10, within: 3.minutes }
    TOO_MANY_ATTEMPTS = "Muitas tentativas. Tente de novo em 3 minutos."

    include Authentication

    private
      # Um navegador tem uma sessão por vez: entrar de novo encerra a anterior.
      def start_session_for(user)
        current_session&.destroy
        @current_session = user.sessions.create!
        cookies.signed.permanent[:session_id] = { value: @current_session.id, httponly: true, same_site: :lax }
      end

      def end_session
        current_session.destroy
        @current_session = nil
        cookies.delete(:session_id)
        session.delete(:after_onboarding)
      end

      def redirect_to_requested_page
        redirect_to ReturnPath.for(session.delete(:return_to)), status: :see_other
      end

      def redirect_authenticated
        redirect_to root_path if authenticated?
      end
  end
end
