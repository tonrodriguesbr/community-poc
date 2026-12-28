# API pública do módulo de contas.
module Identity
  # Prefixo das tabelas: Identity::User grava em identity_users.
  def self.table_name_prefix = "identity_"

  # Os perfis das contas que existem, sem ordem garantida. Em lote, para uma lista não fazer uma
  # consulta por pessoa.
  def self.profiles(ids) = User.where(id: ids).map(&:profile)

  # O perfil da conta com esse e-mail, ou nil.
  def self.profile_by_email(email) = User.find_by(email:)&.profile
end
