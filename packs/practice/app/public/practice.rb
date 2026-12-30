# API pública do módulo de prática.
module Practice
  # Prefixo das tabelas: Practice::Incident grava em practice_incidents.
  def self.table_name_prefix = "practice_"

  # O incidente a mostrar na página inicial e em que ponto a pessoa está nele, ou nil.
  def self.weekly_incident(user_id)
    investigation = Investigation.to_suggest(user_id:) or return

    # Quem tem pouco tempo começa pelo que cabe nele, até dar o palpite.
    comes_first = !investigation.answered? && Identity.preferences(user_id).short_on_time?

    released, upcoming = investigation.clues.partition(&:released?)

    WeeklyIncident.new(id: investigation.incident_id, title: investigation.title,
      this_week: investigation.this_week?, state: investigation.state, opened_clues: released.count(&:open?),
      clues_count: released.size, next_clue_on: upcoming.first&.released_on, comes_first:)
  end

  # O incidente em que a pessoa deu palpite e cuja causa saiu sem que ela a visse, ou nil. Com vários, o mais
  # novo.
  def self.revealed_incident(user_id)
    Investigation.to_reveal(user_id:)&.then { RevealedIncident.new(id: it.incident_id, title: it.title) }
  end

  # Em quantos incidentes a pessoa abriu pistas, publicou evidências, deu o primeiro palpite ou o diagnóstico em cada dia do intervalo:
  # { Date => Integer }, só com os dias em que há algo.
  def self.activity_counts(user_id:, days:) = ActivityLog.new(user_id:, days:).counts

  # O que a contagem de um dia soma, em Practice::Activity.
  def self.activities(user_id:, day:) = ActivityLog.new(user_id:, days: day..day).to_a
end
