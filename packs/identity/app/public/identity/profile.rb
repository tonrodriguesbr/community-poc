module Identity
  # O que os outros módulos podem saber de uma pessoa, e o que uma pessoa vê de outra. O e-mail e o
  # tempo por semana ficam de fora.
  Profile = Data.define(:id, :name, :headline, :current_work) do
    def first_name = name.split.first

    # Do primeiro e do último nome: "Maria Fernanda Albuquerque" vira "MA".
    def initials
      first, *others = name.split
      [ first, others.last ].compact.map { it[/\A\X/].upcase }.join
    end
  end
end
