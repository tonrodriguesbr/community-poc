module Identity
  # "Agora não": o aviso para completar o primeiro acesso não volta.
  class OnboardingDismissalsController < ApplicationController
    def create
      User.find(current_user_id).close_onboarding
      redirect_to root_path, status: :see_other
    end
  end
end
