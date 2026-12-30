module Practice
  # Um incidente em que a pessoa trabalhou em um dia. kind é :investigated_incident, quando ela abriu pistas ou publicou
  # evidências,
  # ou :diagnosed_incident, no dia do primeiro palpite ou do diagnóstico. Nada da causa real nem da escolhida.
  Activity = Data.define(:kind, :incident_id, :title)
end
