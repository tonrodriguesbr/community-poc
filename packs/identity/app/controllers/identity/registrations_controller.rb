module Identity
  class RegistrationsController < ApplicationController
    allow_unauthenticated_access

    def new
      @user = User.new
    end

    def create
      @user = User.new(params.permit(:name, :email, :password))

      if @user.register
        start_session_for @user
        redirect_to root_path, status: :see_other
      else
        render :new, status: :unprocessable_content
      end
    end
  end
end
