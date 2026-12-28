module Identity
  # O que a pessoa contou para montar as telas dela. Nunca vai para a tela de outra pessoa.
  # learning_topics traz as chaves dos assuntos que ela quer aprender.
  Preferences = Data.define(:learning_topics)
end
