# Cria incidentes para os testes. As pessoas são só IDs: Practice não guarda nada das contas.
module IncidentFactory
  ANA = 1
  BETO = 2

  MONDAY = Date.new(2026, 12, 28)
  NEXT_MONDAY = MONDAY + 7

  private
    # clues: a posição de cada pista, que é o dia dela. causes: quantas são. actual: a posição de cada causa real.
    def build_incident(published_on: MONDAY, clues: 1..5, causes: 4, actual: [ 2 ], title: "Checkout lento", **)
      Practice::Incident.new(title:, situation: "Desde as 14h.", explanation: "Faltou o ANALYZE.",
        published_on:, **).tap do |incident|
        clues.each { |n| incident.clues.build(kind: "log", title: "Pista #{n}", body: "conteúdo #{n}", position: n) }
        1.upto(causes) { |n| incident.causes.build(description: "Causa #{n}", position: n, actual: n.in?(actual)) }
      end
    end

    def create_incident(**) = build_incident(**).tap(&:save!)

    def investigation_of(user_id, incident) = Practice::Investigation.of(user_id:, incident_id: incident.id)

    def open_clue(user_id, clue) = Practice::Investigation.open_clue(clue.id, user_id:)

    def guess(user_id, incident, cause) = Practice::Investigation.guess(incident.id, user_id:, cause_id: cause&.id)

    def diagnose(user_id, incident, cause) = Practice::Investigation.diagnose(incident.id, user_id:, cause_id: cause&.id)

    def publish(user_id, incident, clue:, cause:, stance: "points_to", body: "Porque sim.")
      Practice::Investigation.publish_evidence(incident.id, user_id:, clue_id: clue&.id, cause_id: cause&.id, stance:, body:)
    end
end
