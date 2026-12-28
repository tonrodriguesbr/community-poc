module Practice
  # O incidente que Sua semana mostra. state é :not_started, :investigating ou :diagnosed. Nada da
  # causa real nem da explicação: quem ainda não concluiu também recebe este objeto.
  WeeklyIncident = Data.define(:id, :title, :this_week, :state)
end
