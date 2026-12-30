module Practice
  # O que a pessoa escreve no quadro de evidências.
  class EvidencesController < ApplicationController
    rescue_from(NoAccess) { head :forbidden }

    before_action :set_own_evidence, only: %i[ edit update delete destroy ]

    def create
      @evidence = Investigation.publish_evidence(params[:incident_id], user_id: current_user_id,
        **%i[ clue_id cause_id stance body ].index_with { text_param(it) })
      @investigation = Investigation.of(user_id: current_user_id, incident_id: params[:incident_id])

      respond_to do |format|
        if @evidence.persisted?
          format.html { redirect_to_board "evidence_#{@evidence.id}" }
          format.turbo_stream
        else
          format.html { render "practice/incidents/show", status: :unprocessable_content }
          format.turbo_stream { render :refused, status: :unprocessable_content }
        end
      end
    end

    # Depois da semana, não há o que editar.
    def edit
      redirect_to incident_path(@investigation.incident_id, anchor: "board_heading") if @investigation.week_over?
    end

    def update
      if @evidence.edit(user_id: current_user_id, stance: text_param(:stance), body: text_param(:body))
        redirect_to_board "evidence_#{@evidence.id}"
      else
        render :edit, formats: :html, status: :unprocessable_content
      end
    end

    # A confirmação. Só destroy apaga.
    def delete
    end

    def destroy
      @evidence.remove(user_id: current_user_id)
      redirect_to_board "board_heading"
    end

    private
      def set_own_evidence
        @evidence = Evidence.find(params[:id])
        @evidence.require_author(current_user_id)
        @investigation = @evidence.investigation
      end

      # O Turbo perde a âncora de um redirecionamento, e a página leva o foco ao elemento (arrival_controller.js).
      def redirect_to_board(id)
        redirect_to incident_path(@investigation.incident_id, anchor: id), status: :see_other, flash: { focus: id }
      end

      # Um campo do formulário. Em outro formato, como uma lista ou um arquivo, não vale.
      def text_param(name) = params[name].then { it if it.is_a?(String) }
  end
end
