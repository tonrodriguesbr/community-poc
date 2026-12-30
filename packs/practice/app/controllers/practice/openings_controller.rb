module Practice
  # Abre uma pista.
  class OpeningsController < ApplicationController
    def create
      @investigation = Investigation.open_clue(params[:clue_id], user_id: current_user_id)
      @clue = @investigation.clues.find { it.id == params[:clue_id].to_i }

      respond_to do |format|
        format.html { redirect_to incident_path(@investigation.incident_id, anchor: "clue_#{@clue.id}"), status: :see_other }
        format.turbo_stream
      end
    end
  end
end
