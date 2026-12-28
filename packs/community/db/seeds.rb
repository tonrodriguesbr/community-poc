# As conversas de demonstração do espaço geral, entre as contas fictícias de Identity. As datas caem nas
# duas semanas antes da semana em que o seed roda. Uma conversa que já existe fica como está, com as
# respostas e as datas, mesmo em outra semana.
#
# at é o dia, de 0 (a primeira segunda-feira) a 13 (o último domingo), e a hora. accepted é a posição da
# resposta aceita.
conversations = [
  {
    topic: "postgresql", author: "bruna.membro", at: [ 0, "09:12" ], accepted: 1,
    body: <<~TEXT,
      Ontem uma migration parou a escrita na tabela de pedidos por quatro minutos. Ela só criava um índice:

      ```ruby
      add_index :orders, :customer_id
      ```

      A tabela tem 60 milhões de linhas. Como vocês criam índice em tabela grande sem parar tudo?
    TEXT
    answers: [
      { author: "gil.membro", at: [ 0, "09:40" ], body: <<~TEXT },
        Aqui a gente rodava de madrugada. Funciona até o dia em que alguém tem pressa.
      TEXT
      { author: "otavio.instrutor", at: [ 0, "10:05" ], body: <<~TEXT },
        O `CREATE INDEX` comum bloqueia a escrita até terminar. O `CONCURRENTLY` demora mais, mas deixa a tabela em uso:

        ```ruby
        class AddCustomerIndexToOrders < ActiveRecord::Migration[8.1]
          disable_ddl_transaction!

          def change
            add_index :orders, :customer_id, algorithm: :concurrently
          end
        end
        ```

        O `disable_ddl_transaction!` é obrigatório, porque esse comando não roda dentro de uma transação.
      TEXT
      { author: "bruna.membro", at: [ 1, "14:22" ], body: <<~TEXT }
        Rodei hoje no horário de pico, e ninguém percebeu. Só um cuidado para quem vier depois: se ele falhar no meio, sobra um índice **inválido**, que ocupa espaço e não é usado nas consultas. É preciso apagar e criar de novo.
      TEXT
    ]
  },
  {
    topic: "testing", author: "caio.membro", at: [ 1, "11:30" ], accepted: 0,
    body: <<~TEXT,
      Tenho um teste que passa sempre na minha máquina e falha uma vez a cada dez no CI:

      ```ruby
      assert_equal [first, second], Order.recent.to_a
      ```

      O `recent` ordena por `created_at`. Já aumentei o tempo de espera e não mudou nada. Por onde vocês começam?
    TEXT
    answers: [
      { author: "helena.membro", at: [ 1, "11:52" ], body: <<~TEXT },
        Pela ordem. Se os dois pedidos nascem no mesmo instante, por exemplo com o relógio parado no teste, o banco pode devolver qualquer um primeiro. Falta um desempate:

        ```ruby
        scope :recent, -> { order(created_at: :desc, id: :desc) }
        ```

        E não é só problema do teste: em produção, a mesma linha poderia aparecer em duas páginas da lista.
      TEXT
      { author: "caio.membro", at: [ 1, "15:10" ], body: <<~TEXT }
        Era isso, o teste usa `freeze_time`. Rodei 200 vezes sem nenhuma falha.
      TEXT
    ]
  },
  {
    topic: "architecture", author: "dalva.membro", at: [ 2, "10:18" ],
    body: <<~TEXT,
      Nosso monólito tem oito anos e quatro times. A proposta na mesa é separar cobrança em um serviço. Antes disso, eu queria tentar módulos dentro do próprio monólito.

      Quem já passou por isso: o que fez vocês escolherem um ou outro?
    TEXT
    answers: [
      { author: "marina.instrutora", at: [ 2, "11:02" ], body: <<~TEXT },
        Eu começaria pelos módulos. Se vocês não conseguem separar cobrança dentro do mesmo código, a rede no meio só vai esconder o problema.

        Uma pergunta que ajuda: quantas tabelas de cobrança os outros times leem direto hoje?
      TEXT
      { author: "elias.membro", at: [ 2, "13:47" ], body: <<~TEXT },
        Fomos direto para o serviço. Dois motivos eram reais:

        - o time de cobrança precisava publicar sem esperar os outros;
        - a auditoria exigia acesso separado aos dados.

        Sem isso, não teria valido. Passamos meses resolvendo falha de rede em algo que antes era uma chamada de método.
      TEXT
      { author: "dalva.membro", at: [ 3, "09:05" ], body: <<~TEXT }
        Contei: são 14 consultas de outros times nas tabelas de cobrança. Vou começar por elas.
      TEXT
    ]
  },
  {
    topic: "observability", author: "helena.membro", at: [ 3, "16:40" ], answers: [],
    body: <<~TEXT
      Estamos trocando os logs de texto por JSON. Já decidimos incluir o ID da requisição, a rota, a duração e o ID da conta.

      O que vocês colocaram depois que fez diferença em um incidente? E o que se arrependeram de colocar?
    TEXT
  },
  {
    topic: "jobs", author: "elias.membro", at: [ 4, "08:55" ], accepted: 1,
    body: <<~TEXT,
      Um job nosso enviou o mesmo e-mail duas vezes para uns 300 clientes. O worker foi reiniciado durante um deploy, e os jobs que estavam no meio voltaram para a fila.

      Dá para garantir que um job rode exatamente uma vez?
    TEXT
    answers: [
      { author: "igor.membro", at: [ 4, "09:20" ], body: <<~TEXT },
        Dá para aumentar o tempo que o worker espera antes de encerrar. Diminui bastante, mas não resolve quando a máquina cai.
      TEXT
      { author: "lia.instrutora", at: [ 4, "09:48" ], body: <<~TEXT },
        Exatamente uma vez, não. O que dá é fazer a segunda execução não ter efeito. Registre o envio com um índice único antes de enviar:

        ```ruby
        def perform(campaign_id, customer_id)
          Delivery.create!(campaign_id:, customer_id:)
          CampaignMailer.offer(campaign_id, customer_id).deliver_now
        rescue ActiveRecord::RecordNotUnique
          # Outra execução já cuidou deste cliente.
        end
        ```

        Em troca, se o processo cair entre as duas linhas, aquele cliente fica sem o e-mail. Para uma campanha, prefiro isso a enviar duas vezes. Para uma cobrança, eu usaria a chave de idempotência do gateway.
      TEXT
      { author: "elias.membro", at: [ 4, "11:15" ], body: <<~TEXT }
        Fez sentido escolher qual dos dois erros é o menos pior. Ficou com o índice único em `campaign_id, customer_id`.
      TEXT
    ]
  },
  {
    topic: "rails", author: "igor.membro", at: [ 5, "19:25" ],
    body: <<~TEXT,
      Quando vocês usam Turbo Frame e quando usam Turbo Stream? Aqui cada tela foi feita de um jeito, e a revisão de código virou discussão de gosto.
    TEXT
    answers: [
      { author: "lia.instrutora", at: [ 6, "10:30" ], body: <<~TEXT }
        A regra que eu uso:

        1. uma parte da página muda e o pedido saiu dela mesma: **frame**;
        2. uma ação muda duas ou mais partes da página: **stream**;
        3. a página inteira muda: nenhum dos dois, só um link.

        Na dúvida, comece pelo mais simples, que é o link.
      TEXT
    ]
  },
  {
    topic: "postgresql", author: "caio.membro", at: [ 7, "10:02" ], accepted: 0,
    body: <<~TEXT,
      Tenho um índice em `email`, e mesmo assim esta consulta lê a tabela inteira:

      ```sql
      SELECT * FROM users WHERE lower(email) = 'ana@example.com';
      ```

      O `ANALYZE` está em dia. O que estou deixando passar?
    TEXT
    answers: [
      { author: "marina.instrutora", at: [ 7, "10:21" ], body: <<~TEXT },
        O índice guarda `email`, e a consulta procura `lower(email)`. Para o PostgreSQL, são coisas diferentes. Crie o índice com a mesma expressão:

        ```sql
        CREATE UNIQUE INDEX CONCURRENTLY index_users_on_lower_email
          ON users (lower(email));
        ```

        Se for único, ele também impede duas contas que só diferem em maiúsculas. Confira antes se já não existe alguma.
      TEXT
      { author: "fernanda.membro", at: [ 7, "11:40" ], body: <<~TEXT }
        Outra saída é gravar o e-mail sempre em minúsculas e deixar a consulta sem função nenhuma. Fizemos com `normalizes` no model.
      TEXT
    ]
  },
  {
    topic: "observability", author: "igor.membro", at: [ 8, "14:08" ],
    body: <<~TEXT,
      A média do tempo de resposta está em 120 ms há semanas, mas o suporte recebe reclamação de lentidão todo dia. O que vocês olham além da média?
    TEXT
    answers: [
      { author: "otavio.instrutor", at: [ 8, "14:35" ], body: <<~TEXT },
        O p95 e o p99, separados por rota. A média esconde a cauda: se 2% dos pedidos levam 4 segundos, ela quase não se mexe.

        Olhe também o tamanho da conta. Costuma ser o cliente grande que sofre, e ele é minoria nos pedidos.
      TEXT
      { author: "gil.membro", at: [ 8, "17:12" ], body: <<~TEXT }
        E o tempo de espera na fila, antes de o Rails começar a contar. Aqui a lentidão estava toda ali, e o painel mostrava tudo verde.
      TEXT
    ]
  },
  {
    topic: "architecture", author: "gil.membro", at: [ 9, "09:33" ], accepted: 0,
    body: <<~TEXT,
      Às vezes o nosso job de nota fiscal falha com `RecordNotFound`, e segundos depois o pedido está lá. O código é mais ou menos este:

      ```ruby
      Order.transaction do
        order.save!
        InvoiceJob.perform_later(order.id)
        reserve_stock!(order)
      end
      ```

      A fila fica no Redis. Alguém já viu isso?
    TEXT
    answers: [
      { author: "dalva.membro", at: [ 9, "09:50" ], body: <<~TEXT },
        O job entra na fila antes do commit. Se o worker for rápido, ele procura um pedido que ainda não existe para ele. E, se o `reserve_stock!` falhar, sobra um job de um pedido que nunca existiu.

        Tire o `perform_later` de dentro da transação, ou use `after_commit` no model.
      TEXT
      { author: "gil.membro", at: [ 9, "16:20" ], body: <<~TEXT }
        Movi para depois da transação, e os erros pararam. Eram uns 30 por dia, que a gente tratava como instabilidade.
      TEXT
    ]
  },
  {
    topic: "testing", author: "fernanda.membro", at: [ 10, "13:15" ], answers: [],
    body: <<~TEXT
      Integramos com três gateways de pagamento, e os testes usam respostas gravadas há dois anos. Mês passado um deles mudou um campo, e só descobrimos em produção.

      Como vocês ficam sabendo que a API de outra empresa mudou, sem deixar o CI dependendo dela?
    TEXT
  },
  {
    topic: "jobs", author: "fernanda.membro", at: [ 11, "10:44" ],
    body: <<~TEXT,
      Um parceiro ficou fora do ar por uma hora, e nossos jobs tentaram de novo até desistir. Quando ele voltou, 8 mil jobs estavam na lista de falhas.

      Hoje são 5 tentativas em 10 minutos. Quantas vocês usam para uma API de terceiro?
    TEXT
    answers: [
      { author: "otavio.instrutor", at: [ 11, "11:20" ], body: <<~TEXT }
        Pense no tempo total, e não na quantidade. Se uma queda de uma hora é normal, as tentativas precisam cobrir mais do que isso, com intervalos crescentes:

        ```ruby
        retry_on Partner::Unavailable, wait: :polynomially_longer, attempts: 10
        ```

        O intervalo já vem com uma variação aleatória, para os 8 mil não voltarem todos no mesmo segundo. E repita só o que pode melhorar sozinho: um erro 422 vai falhar nas dez.
      TEXT
    ]
  },
  {
    topic: "rails", author: "bruna.membro", at: [ 13, "20:10" ], answers: [],
    body: <<~TEXT
      Vamos sair do Rails 7.1 para o 8.1, com umas 140 gems no projeto. Vocês sobem uma versão por vez ou vão direto? E como dividem isso em PRs que dê para revisar?
    TEXT
  }
]

first_monday = Time.zone.today.beginning_of_week - 2.weeks
time = ->((day, hour)) { Time.zone.parse("#{first_monday + day} #{hour}") }
person = ->(login) { Identity.profile_by_email("#{login}@example.com").id }

Community::Question.transaction do
  conversations.each do |data|
    question = Community::Question.publish(user_id: person[data[:author]], topic: data[:topic], body: data[:body])
    next unless question.previously_new_record?

    started_at = time[data[:at]]
    question.update_columns(created_at: started_at, updated_at: started_at)
    answers = data[:answers].map do |answer|
      answered_at = time[answer[:at]]
      question.answers.create!(user_id: person[answer[:author]], body: answer[:body], created_at: answered_at, updated_at: answered_at)
    end
    question.accept(answers[data[:accepted]].id, user_id: question.user_id) if data[:accepted]
  end
end
