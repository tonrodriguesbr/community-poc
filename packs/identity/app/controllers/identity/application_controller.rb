module Identity
  class ApplicationController < ::ApplicationController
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
      end
  end
end
