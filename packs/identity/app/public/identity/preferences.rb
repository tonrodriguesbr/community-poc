module Identity
  # O que a pessoa contou para montar as telas dela. Nunca vai para a tela de outra pessoa.
  # learning_topics traz as chaves dos assuntos que ela quer aprender, e helping_topics, as daqueles em que
  # disse que pode ajudar. weekly_time é "under_1h",
  # "from_1h_to_3h", "over_3h" ou nil. pending_step é o endereço da etapa do primeiro acesso para
  # lembrar, ou nil se não há o que lembrar.
  Preferences = Data.define(:learning_topics, :helping_topics, :weekly_time, :pending_step) do
    def short_on_time? = weekly_time == "under_1h"
  end
end
