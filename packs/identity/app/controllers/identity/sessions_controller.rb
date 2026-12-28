module Identity
  class SessionsController < ApplicationController
    allow_unauthenticated_access only: %i[ new create ]
    before_action :redirect_authenticated, only: :new

    # Combina e-mail e IP, para as tentativas de um estranho não bloquearem outras contas.
    rate_limit(**ATTEMPTS, only: :create,
      by: -> { [ User.normalize_value_for(:email, params[:email].to_s), request.remote_ip ] },
      with: -> { render_form TOO_MANY_ATTEMPTS, status: :too_many_requests })

    def new
    end

    def create
      # Leva o mesmo tempo com ou sem conta, para a demora não revelar quem tem uma.
      user = User.authenticate_by(email: params[:email].to_s, password: params[:password].to_s)

      if user
        start_session_for user
        redirect_to_requested_page
      else
        render_form "E-mail ou senha incorretos", status: :unprocessable_content
      end
    end

    def destroy
      end_session
      redirect_to login_path, status: :see_other
    end

    private
      def render_form(notice, status:)
        @notice = notice
        render :new, status:
      end
  end
end
