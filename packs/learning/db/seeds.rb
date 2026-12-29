# Os cursos de demonstração, com vídeos públicos do YouTube que permitem incorporação. Só
# entram em um banco sem nenhum curso: com a Gestão, completar o que falta desfaria o que alguém editou ou
# removeu pela tela. Só as contas fictícias em members são matriculadas, para as perguntas que elas fazem nas
# aulas.
courses = [
  {
    title: "PostgreSQL: índices e planos de execução",
    topic: "postgresql",
    description: "Como o banco escolhe um índice, como ler o que o EXPLAIN responde e o que mudou no planejador do Postgres 18. Vídeos em português e inglês.",
    instructors: %w[ marina.instrutora@example.com otavio.instrutor@example.com ],
    members: %w[ bruna.membro@example.com caio.membro@example.com dalva.membro@example.com gil.membro@example.com helena.membro@example.com ],
    sections: {
      "Índices e EXPLAIN" => [
        [ "Índices no PostgreSQL: a ferramenta certa para cada consulta", "IQthSUmeyYg", "Plone" ],
        [ "Explaining EXPLAIN: os planos do PostgreSQL por dentro", "n9VR5-Ef9zE", "DjangoCon US" ]
      ],
      "Na prática" => [
        [ "O que há de novo no planejador do Postgres 18", "KoT253k4wBU", "Microsoft Developer" ],
        [ "Como ler a saída do EXPLAIN ANALYZE", "Q8MfWUUwtZo", "ByteDistrict" ]
      ]
    }
  },
  {
    title: "Rails: filas, Hotwire e arquitetura",
    topic: "rails",
    description: "Jobs em segundo plano com Solid Queue, o futuro do Rails com Hotwire e como dividir um monólito em módulos. Vídeos em português e inglês.",
    instructors: %w[ lia.instrutora@example.com ],
    members: %w[ caio.membro@example.com elias.membro@example.com fernanda.membro@example.com igor.membro@example.com ],
    sections: {
      "Filas e jobs" => [
        [ "Solid Queue por dentro", "sEv2AYJiz1U", "Ruby on Rails" ],
        [ "Do Resque ao Solid Queue", "lWMYPHPj1NI", "Ruby Central" ]
      ],
      "Interface e arquitetura" => [
        [ "O futuro do Rails full-stack com Hotwire", "iRjei4nj41o", "Ruby on Rails" ],
        [ "Como criar um monólito modular de verdade", "_G9wgHlFSQA", "Full Cycle" ]
      ]
    }
  }
]

# As decisões nos vídeos, pelo título da aula. Cada minuto fica segundos antes de o vídeo tratar do assunto,
# conferido no que é dito nele. choices tem a opção de cada pessoa, a partir de 0.
decisions = {
  "O que há de novo no planejador do Postgres 18" => {
    minute: "6:32",
    question: "Uma consulta junta a tabela de pedidos com ela mesma, pela chave primária. O que o Postgres 18 faz com essa junção?",
    options: [ "Executa, como está escrita", "Elimina, e lê a tabela uma vez só", "Depende do tamanho da tabela" ],
    choices: { "bruna.membro" => 1, "caio.membro" => 0, "dalva.membro" => 1, "gil.membro" => 2 }
  },
  "Solid Queue por dentro" => {
    minute: "7:23",
    question: "Vários workers buscam jobs na mesma tabela do banco. Que problema aparece primeiro?",
    options: [ "O disco não acompanha as gravações", "Um worker espera o lock do outro", "As conexões com o banco acabam" ],
    choices: { "caio.membro" => 1, "elias.membro" => 2, "fernanda.membro" => 1 }
  },
  "Do Resque ao Solid Queue" => {
    minute: "13:30",
    question: "Como você passaria os jobs do Resque para o Solid Queue, sem parar o app nem perder nenhum?",
    options: [ "Uma fila por vez, com os dois rodando", "Tudo em um deploy, com as filas vazias", "Gravando cada job nos dois, por um tempo" ],
    choices: { "caio.membro" => 2, "elias.membro" => 0, "igor.membro" => 0 }
  }
}

Learning::Course.transaction do
  courses.each do |data|
    course = Learning::Course.new(data.slice(:title, :topic, :description).merge(status: "published"))
    data[:instructors].each { course.course_instructors.build(user_id: Identity.profile_by_email(it).id) }
    course.save!

    data[:sections].each.with_index(1) do |(title, lessons), section_position|
      section = course.sections.create!(title:, position: section_position)

      lessons.each.with_index(1) do |(lesson_title, external_video_id, external_video_author), position|
        section.lessons.create!(title: lesson_title, kind: "video", external_video_id:, external_video_author:, position:)
      end
    end

    data[:members].each { course.enrollments.create!(user_id: Identity.profile_by_email(it).id) }

    course.lessons.where(title: decisions.keys).each do |lesson|
      minute, question, options, choices = decisions[lesson.title].values_at(:minute, :question, :options, :choices)
      decision = lesson.add_decision(minute:, question:, options:, video_id: lesson.external_video_id)
      choices.each do |login, index|
        decision.answer(user_id: Identity.profile_by_email("#{login}@example.com").id, option_id: decision.options[index].id,
          seen: decision.fingerprint)
      end
    end
  end
end if Learning::Course.none?
