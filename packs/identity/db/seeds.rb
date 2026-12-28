# Quem ensina nos cursos de demonstração. Os nomes são fictícios, e ninguém entra nestas contas:
# a senha é aleatória e não aparece em lugar nenhum.
{
  "marina.instrutora@example.com" => "Marina Falcão",
  "otavio.instrutor@example.com" => "Otávio Serrano",
  "lia.instrutora@example.com" => "Lia Montenegro"
}.each do |email, name|
  Identity::User.create_with(name:, password: SecureRandom.base58(32)).find_or_create_by!(email:)
end
