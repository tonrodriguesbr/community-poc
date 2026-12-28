# API pública do módulo de contas.
module Identity
  # Prefixo das tabelas: Identity::User grava em identity_users.
  def self.table_name_prefix = "identity_"
end
