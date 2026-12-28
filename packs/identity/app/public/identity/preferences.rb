module Identity
  # O que a pessoa contou para montar as telas dela. Nunca vai para a tela de outra pessoa.
  # learning_topics traz as chaves dos assuntos que ela quer aprender. weekly_time é "under_1h",
  # "from_1h_to_3h", "over_3h" ou nil.
  Preferences = Data.define(:learning_topics, :weekly_time) do
    def short_on_time? = weekly_time == "under_1h"
  end
end
