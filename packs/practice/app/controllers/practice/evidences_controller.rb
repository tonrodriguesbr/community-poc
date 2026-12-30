module Practice
  # O que a pessoa escreve no quadro de evidências.
  class EvidencesController < ApplicationController
    rescue_from(NotGuessed) { head :forbidden }

    def create
      @evidence = Investigation.publish_evidence(params[:incident_id], user_id: current_user_id,
        **%i[ clue_id cause_id stance body ].index_with { text_param(it) })
      @investigation = Investigation.of(user_id: current_user_id, incident_id: params[:incident_id])

      respond_to do |format|
        if @evidence.persisted?
          format.html { redirect_to incident_path(@investigation.incident_id, anchor: "evidence_#{@evidence.id}"), status: :see_other }
          format.turbo_stream
        else
          format.html { render "practice/incidents/show", status: :unprocessable_content }
          format.turbo_stream { render :refused, status: :unprocessable_content }
        end
      end
    end

    private
      # Um campo do formulário. Em outro formato, como uma lista ou um arquivo, não vale.
      def text_param(name) = params[name].then { it if it.is_a?(String) }
  end
end
