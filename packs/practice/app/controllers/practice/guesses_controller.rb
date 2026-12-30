module Practice
  # Dá ou troca o palpite, durante a semana do incidente.
  class GuessesController < ApplicationController
    def create
      @investigation = Investigation.guess(params[:incident_id], user_id: current_user_id, cause_id: params[:cause_id])
      # A semana acabou, e vale o palpite que já havia.
      return redirect_to incident_path(@investigation.incident_id), status: :see_other if @investigation.diagnosed?
      return refuse if @investigation.errors.any?

      respond_to do |format|
        format.html { redirect_to incident_path(@investigation.incident_id), status: :see_other }
        format.turbo_stream
      end
    end
  end
end
