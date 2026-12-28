module Identity
  # Um assunto de interesses, cursos e conversas. As tabelas guardam a key, e as telas mostram o name.
  Topic = Data.define(:key, :name)

  class Topic
    ALL = {
      "postgresql" => "PostgreSQL",
      "jobs" => "Filas e jobs",
      "architecture" => "Arquitetura",
      "observability" => "Observabilidade",
      "testing" => "Testes",
      "rails" => "Rails"
    }.map { |key, name| new(key:, name:) }.freeze
  end
end
