module Identity
  class SessionsController < ApplicationController
    allow_unauthenticated_access only: :new

    def new
    end

    def destroy
      end_session
      redirect_to login_path, status: :see_other
    end
  end
end
