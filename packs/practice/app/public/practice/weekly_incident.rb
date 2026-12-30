module Practice
  # O incidente que a página inicial mostra. state é :not_started, :investigating ou :guessed, com o palpite
  # dado e a causa ainda por sair. opened_clues diz quantas das clues_count pistas que já saíram a pessoa abriu,
  # e next_clue_on, o dia da próxima, ou nil se todas já saíram. Nada da causa real, da explicação nem da causa
  # que ela escolheu. comes_first diz que ele é a ação principal, antes de qualquer curso.
  WeeklyIncident = Data.define(:id, :title, :this_week, :state, :opened_clues, :clues_count, :next_clue_on, :comes_first) do
    # A pessoa ainda não deu palpite nem diagnóstico.
    def pending? = state != :guessed
  end
end
