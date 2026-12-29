# A página inicial. Fica na aplicação porque junta dados de vários módulos; as regras são deles.
class WeeksController < ApplicationController
  include Identity::Authentication

  def show
    # O progresso muda em outras páginas: voltar pelo navegador não pode mostrar uma antiga.
    no_store

    @continue = Learning.continue_watching(current_user_id)
    @suggestions = @continue ? [] : Learning.suggested_courses(current_user_id)
    @incident = weekly_incident
    @conversations = relevant_conversations
    @returning = @continue.present?
    @pending_step = Identity.preferences(current_user_id).pending_step
  end

  private
    # Uma falha em Practice tira só o bloco dele. O log é a única pista: Rails.error.handle não
    # escreve nada sem um assinante, e o app não tem nenhum.
    def weekly_incident
      Practice.weekly_incident(current_user_id)
    rescue => error
      logger.error "Practice.weekly_incident failed: #{error.class}: #{error.message}"
      nil
    end

    # O mesmo para Community.
    def relevant_conversations
      Community.relevant_questions(user_id: current_user_id)
    rescue => error
      logger.error "Community.relevant_questions failed: #{error.class}: #{error.message}"
      []
    end
end
