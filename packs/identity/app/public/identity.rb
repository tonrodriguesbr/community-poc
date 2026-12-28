# API pública do módulo de contas.
module Identity
  # Prefixo das tabelas: Identity::User grava em identity_users.
  def self.table_name_prefix = "identity_"

  # Os perfis das contas que existem, sem ordem garantida. Em lote, para uma lista não fazer uma
  # consulta por pessoa.
  def self.profiles(ids) = User.where(id: ids).map(&:profile)

  # O perfil da conta com esse e-mail, ou nil.
  def self.profile_by_email(email) = User.find_by(email:)&.profile

  # Se a conta tem o papel de admin agora. Falso sem conta com esse ID.
  def self.admin?(user_id) = User.admin.exists?(id: user_id)

  # Quantas letras a busca de pessoas exige.
  SHORTEST_SEARCH = 2

  # Até 10 pessoas, por parte do nome, sem diferenciar maiúsculas nem acentos, ou pelo e-mail inteiro.
  # Vazio se o termo é curto demais. Só para quem é admin: quem chama confere.
  def self.search_profiles(term) = User.search(term).map(&:profile)

  # De quem é esta sessão, ou nil se ela acabou ou não existe. Não conta como uso: é para o tempo real,
  # que a página abre sozinha. As telas usam Identity::Authentication.
  def self.user_id_for_session(session_id) = Session.resume(session_id, renew: false)&.user_id

  # A lista fixa de assuntos, na ordem em que aparecem.
  def self.topics = Topic::ALL

  # O que a pessoa contou para montar as próprias telas. Sem conta com esse ID, vem tudo vazio.
  def self.preferences(user_id) = (User.find_by(id: user_id) || User.new).preferences
end
