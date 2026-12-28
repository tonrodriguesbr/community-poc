# Contas de demonstração. Os nomes são fictícios, e ninguém entra nelas: a senha é aleatória e não
# aparece em lugar nenhum. Cada uma tem o nome e o que faz, como no primeiro acesso.
instructors = {
  "marina.instrutora@example.com" => [ "Marina Falcão", "Engenheira de dados em um banco digital" ],
  "otavio.instrutor@example.com" => [ "Otávio Serrano", "Staff engineer em um marketplace" ],
  "lia.instrutora@example.com" => [ "Lia Montenegro", "Consultora de Rails" ]
}

# Quem já investigou os incidentes de demonstração. Só estas contas recebem investigações do seed.
members = {
  "bruna.membro@example.com" => [ "Bruna Tavares", "Backend em um e-commerce" ],
  "caio.membro@example.com" => [ "Caio Menezes", "Dev Rails em uma healthtech" ],
  "dalva.membro@example.com" => [ "Dalva Pacheco", "Tech lead em um sistema de gestão" ],
  "elias.membro@example.com" => [ "Elias Rocha", "Backend em uma plataforma de marketing" ],
  "fernanda.membro@example.com" => [ "Fernanda Quirino", "Dev sênior em uma fintech" ],
  "gil.membro@example.com" => [ "Gil Assunção", "Backend em logística" ],
  "helena.membro@example.com" => [ "Helena Prado", "SRE em uma empresa de mídia" ],
  "igor.membro@example.com" => [ "Igor Valadares", "Full stack em uma edtech" ]
}

instructors.merge(members).each do |email, (name, headline)|
  user = Identity::User.create_with(name:, password: SecureRandom.base58(32)).find_or_create_by!(email:)
  user.update!(headline:) if user.headline.blank?
end
