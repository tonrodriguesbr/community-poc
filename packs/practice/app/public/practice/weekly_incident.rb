module Practice
  # O incidente que a página inicial mostra. state é :not_started, :investigating ou :diagnosed, e
  # opened_clues, quantas das clues_count pistas que já saíram a pessoa abriu. next_clue_on é o dia da
  # próxima, ou nil se todas já saíram. Nada da causa real nem da explicação: quem ainda não concluiu também
  # recebe este objeto. comes_first diz que ele é a ação principal, antes de qualquer curso.
  WeeklyIncident = Data.define(:id, :title, :this_week, :state, :opened_clues, :clues_count, :next_clue_on, :comes_first)
end
