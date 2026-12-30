module Practice
  class IncidentsController < ApplicationController
    def index
      @investigations = Investigation.of_each_incident(user_id: current_user_id)
    end

    def show
      @investigation = Investigation.of(user_id: current_user_id, incident_id: params[:id])
      @investigation.see_result
      # Quem volta da confirmação encontra a causa ainda marcada.
      @cause_id = params[:cause_id]
    end
  end
end
