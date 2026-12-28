# Contas de demonstração. Os nomes são fictícios, e ninguém entra nelas: a senha é aleatória e não
# aparece em lugar nenhum.
instructors = {
  "marina.instrutora@example.com" => "Marina Falcão",
  "otavio.instrutor@example.com" => "Otávio Serrano",
  "lia.instrutora@example.com" => "Lia Montenegro"
}

# Quem já investigou os incidentes de demonstração. Só estas contas recebem investigações do seed.
members = {
  "bruna.membro@example.com" => "Bruna Tavares",
  "caio.membro@example.com" => "Caio Menezes",
  "dalva.membro@example.com" => "Dalva Pacheco",
  "elias.membro@example.com" => "Elias Rocha",
  "fernanda.membro@example.com" => "Fernanda Quirino",
  "gil.membro@example.com" => "Gil Assunção",
  "helena.membro@example.com" => "Helena Prado",
  "igor.membro@example.com" => "Igor Valadares"
}

instructors.merge(members).each do |email, name|
  Identity::User.create_with(name:, password: SecureRandom.base58(32)).find_or_create_by!(email:)
end
