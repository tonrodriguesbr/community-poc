# API pública do módulo de comunidade.
module Community
  # Prefixo das tabelas: Community::Question grava em community_questions.
  def self.table_name_prefix = "community_"

  # Até limit conversas em que vale a pena a pessoa entrar, da mais importante para a menos, com o motivo.
  def self.relevant_questions(user_id:, limit: 3) = WeeklyPicks.new(user_id, limit:).to_a
end
