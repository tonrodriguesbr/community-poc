# A página inicial. Fica na aplicação porque junta dados de vários módulos; as regras são deles.
class WeeksController < ApplicationController
  include Identity::Authentication

  def show
    # O progresso muda em outras páginas: voltar pelo navegador não pode mostrar uma antiga.
    no_store

    @continue = Learning.continue_watching(current_user_id)
    @suggestions = @continue ? [] : Learning.suggested_courses(current_user_id)
    @incident = isolated("Practice.weekly_incident") { Practice.weekly_incident(current_user_id) }
    @revealed = isolated("Practice.revealed_incident") { Practice.revealed_incident(current_user_id) }
    @conversations = isolated("Community.relevant_questions") { Community.relevant_questions(user_id: current_user_id) } || []
    @pending_step = Identity.preferences(current_user_id).pending_step
    @map = contributions_map
    @returning = @continue.present? || !@map.empty?
  end

  private
    def contributions_map
      days = HeatMap.period
      asked = { user_id: current_user_id, days: }

      HeatMap.new(days, [
        isolated("Learning.activity_counts") { Learning.activity_counts(**asked) },
        isolated("Community.activity_counts") { Community.activity_counts(**asked) },
        isolated("Practice.activity_counts") { Practice.activity_counts(**asked) }
      ])
    end
end
