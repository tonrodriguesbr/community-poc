module Practice
  # Um incidente em que a pessoa trabalhou em um dia. kind é :investigated_incident, quando ela abriu pistas,
  # ou :diagnosed_incident. Nada da causa real nem da escolhida.
  Activity = Data.define(:kind, :incident_id, :title)
end
