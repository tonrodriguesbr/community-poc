module ApplicationCable
  # O tempo real só aceita quem está logado. Ficar conectado não conta como uso da sessão.
  class Connection < ActionCable::Connection::Base
    identified_by :user_id

    def connect
      self.user_id = Identity.user_id_for_session(cookies.signed[:session_id]) || reject_unauthorized_connection
    end
  end
end
