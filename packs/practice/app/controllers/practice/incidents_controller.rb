module Practice
  class IncidentsController < ApplicationController
    def show
      @investigation = Investigation.of(user_id: current_user_id, incident_id: params[:id])
      # Quem volta da confirmação encontra a causa ainda marcada.
      @cause_id = params[:cause_id]
    end
  end
end
