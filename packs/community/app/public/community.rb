# API pública do módulo de comunidade.
module Community
  # Prefixo das tabelas: Community::Question grava em community_questions.
  def self.table_name_prefix = "community_"

  # Até limit conversas em que vale a pena a pessoa entrar, da mais importante para a menos, com o motivo.
  def self.relevant_questions(user_id:, limit: 3) = WeeklyPicks.new(user_id, limit:).to_a

  # Quantas conversas a pessoa abriu, e em quantas de outras pessoas respondeu, em cada dia do intervalo:
  # { Date => Integer }, só com os dias em que há algo. Só as que ela ainda pode abrir.
  def self.activity_counts(user_id:, days:) = ActivityLog.new(user_id:, days:).counts

  # O que a contagem de um dia soma, em Community::Activity.
  def self.activities(user_id:, day:) = ActivityLog.new(user_id:, days: day..day).to_a
end
