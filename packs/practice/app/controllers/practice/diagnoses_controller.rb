module Practice
  class DiagnosesController < ApplicationController
    # Mostra a causa escolhida e pede a confirmação. Não grava nada.
    def new
      @investigation = Investigation.of(user_id: current_user_id, incident_id: params[:incident_id])
      return redirect_to incident_path(@investigation.incident_id) if @investigation.diagnosed?

      @cause = @investigation.choose(params[:cause_id])
      refuse unless @cause
    end

    def create
      @investigation = Investigation.diagnose(params[:incident_id], user_id: current_user_id, cause_id: params[:cause_id])
      return refuse unless @investigation.diagnosed?

      redirect_to incident_path(@investigation.incident_id), status: :see_other
    end

    private
      def refuse = render("practice/incidents/show", status: :unprocessable_content)
  end
end
