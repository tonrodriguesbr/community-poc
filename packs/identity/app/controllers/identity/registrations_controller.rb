module Identity
  class RegistrationsController < ApplicationController
    allow_unauthenticated_access
    before_action :redirect_authenticated, only: :new

    rate_limit(**ATTEMPTS, only: :create, with: -> { refuse_attempt })

    def new
      @user = User.new
    end

    def create
      @user = User.new(params.permit(:name, :email, :password))

      if @user.register
        start_session_for @user
        session[:after_onboarding] = ReturnPath.keep(session.delete(:return_to), user_id: @user.id)
        redirect_to onboarding_step_path(Onboarding.first_step), status: :see_other
      else
        render :new, status: :unprocessable_content
      end
    end

    private
      # Sem a senha: calcular o hash dela é caro, e é isso que o limite evita.
      def refuse_attempt
        @user = User.new(params.permit(:name, :email))
        @notice = TOO_MANY_ATTEMPTS
        render :new, status: :too_many_requests
      end
  end
end
