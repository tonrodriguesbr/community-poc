module Practice
  # O diagnóstico definitivo de quem não deu palpite na semana do incidente.
  class DiagnosesController < ApplicationController
    # Mostra a causa escolhida e pede a confirmação. Não grava nada.
    def new
      @investigation = Investigation.of(user_id: current_user_id, incident_id: params[:incident_id])
      return redirect_to incident_path(@investigation.incident_id) if @investigation.answered?

      @cause = @investigation.choose(params[:cause_id])
      # Na semana, não há o que confirmar: a pessoa dá um palpite.
      return redirect_to incident_path(@investigation.incident_id, cause_id: @cause&.id) unless @investigation.week_over?

      refuse unless @cause
    end

    def create
      @investigation = Investigation.diagnose(params[:incident_id], user_id: current_user_id, cause_id: params[:cause_id])
      return refuse if @investigation.errors.any?

      redirect_to incident_path(@investigation.incident_id), status: :see_other
    end
  end
end
