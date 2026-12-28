module Identity
  # O primeiro acesso, e a edição das respostas depois dele. Só alcança a conta da sessão: nenhum
  # endereço leva o ID de uma pessoa.
  class OnboardingStepsController < ApplicationController
    # Voltar pelo navegador precisa mostrar o que está gravado agora.
    before_action :no_store
    before_action :set_step_and_user

    def show
    end

    def update
      if save_answers
        redirect_to next_path, status: :see_other
      else
        render :show, status: :unprocessable_content
      end
    end

    private
      def set_step_and_user
        @step = params[:step]
        # Outro objeto que não o de current_profile: com erro, o cartão continua no que está gravado.
        @user = User.find(current_user_id)
      end

      # Cada etapa grava só as próprias respostas. Sem nenhum assunto marcado, o navegador não envia a
      # lista. O que chega em outro formato vai para o model, que recusa: um permit o descartaria, e a
      # falta apagaria os assuntos gravados.
      def save_answers
        case @step
        when "apresentacao" then @user.update(params.permit(:headline, :current_work))
        when "assuntos" then @user.choose_topics(learn: params.fetch(:learn, []), help: params.fetch(:help, []))
        when "tempo"
          answers = params.permit(:weekly_time).to_h
          later? ? @user.update(answers) : @user.finish_onboarding(answers)
        end
      end

      # "Preencher depois".
      def later? = params.key?(:later)

      def next_path
        following = Onboarding.step_after(@step) unless later?

        if following
          onboarding_step_path(following)
        else
          ReturnPath.after_onboarding(session.delete(:after_onboarding), user_id: current_user_id)
        end
      end
  end
end
