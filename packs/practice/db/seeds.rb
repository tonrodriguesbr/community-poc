# Os incidentes de demonstração: o mais novo sai na segunda-feira da semana em que o seed roda, e
# os outros, nas duas anteriores. Rodar de novo só cria o que falta: datas, textos e investigações
# ficam como estão, para um caso já resolvido não voltar como novidade.
#
# clues tem uma pista por dia, de segunda a sexta, e a que resolve o caso fica para o fim da semana.
#
# Em investigations, o que cada membro fictício de Identity fez em cada dia, contado a partir da segunda-feira
# do incidente: as pistas que abriu e, se deu ou trocou o palpite, a causa. Depois do sétimo dia, a causa é um
# diagnóstico. Os números são as posições nas listas dele.
#
# Em evidences, o que cada um publicou no quadro: quem, o dia, a pista, a causa, o que a pista diz sobre ela e a
# frase. A pessoa já abriu a pista e já deu um palpite, nesse dia ou antes.
#
# Só entra o que já teria acontecido quando o seed roda.
incidents = [
  {
    title: "O checkout ficou lento às 14h, sem deploy",
    course: "PostgreSQL: índices e planos de execução",
    situation: <<~TEXT,
      Às 14:02, o tempo para fechar um pedido passou de 0,6 para 1,8 segundo e não voltou mais. O último deploy foi no dia anterior, e nenhuma configuração mudou.

      Às 14h começou a campanha 87: cada cliente da lista recebeu um cupom, e o checkout procura um cupom para todo pedido. O tráfego subiu, mas ficou abaixo do que o sistema aguentou no mês passado.
    TEXT
    explanation: <<~TEXT,
      A carga da campanha colocou 1,8 milhão de linhas na tabela de cupons, que está com o autovacuum desligado. É ele que dispara o ANALYZE sozinho. Sem isso, as estatísticas ficaram como eram antes da carga, e nelas a campanha 87 não existe.

      Para o planejador, filtrar pela campanha 87 devolveria uma linha. Ele escolheu o índice da campanha, leu 1,8 milhão de cupons e descartou todos, em cada pedido. Sozinha, a consulta leva 158 ms; com dezenas ao mesmo tempo disputando a CPU, passa de 1 segundo. A pista é a distância entre o rows=1 estimado e o Rows Removed by Filter: 1800000.

      O índice que resolve já existia. A carga terminou antes da lentidão, e ninguém esperava por trava. A fila do pool cresceu depois, porque cada conexão passou a ficar ocupada por mais tempo. O gateway não mudou.

      Um ANALYZE na tabela devolve o índice do cliente, e a consulta volta a levar menos de 1 ms. Para não repetir: ligar o autovacuum de novo e rodar ANALYZE no fim de toda carga grande.
    TEXT
    clues: [
      [ "metric", "tempo de cada etapa do checkout", <<~TEXT ],
        p95 por etapa, em ms

        hora    carrinho   cupom   frete   gateway   total
        13:30         42       3      88       455     588
        13:45         41       3      90       461     595
        14:00         43       4      87       458     592
        14:05         44    1190      91       460    1785
        14:15         43    1212      89       452    1796
        14:30         42    1207      90       457    1796
      TEXT
      [ "metric", "travas e conexões do banco", <<~TEXT ],
        hora    esperando trava   conexões em uso   fila do pool
        13:45                 0           11 / 40              0
        13:55                 0           12 / 40              0
        14:00                 0           13 / 40              0
        14:05                 0           38 / 40              0
        14:10                 0           40 / 40              6
        14:15                 0           40 / 40              9
      TEXT
      [ "log", "carga da campanha 87", <<~TEXT ],
        13:41:07 INFO  campaign_import campaign=87 start file=vouchers_87.csv
        13:47:32 INFO  campaign_import campaign=87 rows=600000
        13:53:10 INFO  campaign_import campaign=87 rows=1200000
        13:58:24 INFO  campaign_import campaign=87 rows=1800000
        13:58:24 INFO  campaign_import campaign=87 commit
        13:58:25 INFO  campaign_import campaign=87 done duration=1038s errors=0
      TEXT
      [ "explain", "consulta do cupom", <<~TEXT ],
        EXPLAIN ANALYZE
        SELECT * FROM coupons WHERE campaign_id = 87 AND customer_id = 482113;

         Index Scan using index_coupons_on_campaign_id on coupons  (cost=0.43..8.45 rows=1 width=44) (actual time=158.408..158.409 rows=0.00 loops=1)
           Index Cond: (campaign_id = 87)
           Filter: (customer_id = 482113)
           Rows Removed by Filter: 1800000
           Index Searches: 1
         Planning Time: 0.113 ms
         Execution Time: 158.418 ms
      TEXT
      [ "code", "definição da tabela de cupons", <<~TEXT ]
        CREATE TABLE coupons (
          id             bigserial PRIMARY KEY,
          campaign_id    bigint NOT NULL,
          customer_id    bigint NOT NULL,
          code           text NOT NULL,
          discount_cents integer NOT NULL,
          redeemed_at    timestamptz
        ) WITH (autovacuum_enabled = false);

        CREATE INDEX index_coupons_on_campaign_id ON coupons (campaign_id);
        CREATE INDEX index_coupons_on_customer_id ON coupons (customer_id);
      TEXT
    ],
    causes: [
      "Falta um índice para a consulta do cupom",
      "A carga da campanha deixou a tabela de cupons travada para o checkout",
      "O pool de conexões ficou pequeno para o tráfego da campanha",
      "As estatísticas da tabela de cupons ficaram para trás depois da carga",
      "O gateway de pagamento ficou lento"
    ],
    actual: 4,
    investigations: {
      "bruna" => { 1 => [ [ 1 ], 1 ], 2 => [ [ 2 ] ], 3 => [ [ 3 ] ], 4 => [ [ 4 ], 4 ], 5 => [ [ 5 ] ] },
      "caio" => { 1 => [ [ 1 ], 1 ], 4 => [ [ 4 ] ] },
      "dalva" => { 1 => [ [ 1 ], 2 ], 2 => [ [ 2 ], 1 ], 3 => [ [ 3 ], 4 ], 4 => [ [ 4 ] ], 5 => [ [ 5 ] ] },
      "elias" => { 2 => [ [ 1, 2 ], 3 ] },
      "fernanda" => { 3 => [ [ 1, 3 ], 2 ] },
      "gil" => { 1 => [ [ 1 ], 3 ], 2 => [ [ 2 ] ], 4 => [ [ 4 ], 1 ] },
      "helena" => { 1 => [ [ 1 ] ], 2 => [ [ 2 ] ] }
    },
    evidences: [
      [ "bruna", 1, 1, 1, "points_to", "Só a etapa do cupom subiu, de 4 para 1190 ms. Tem cara de consulta lendo linhas demais." ],
      [ "caio", 1, 1, 5, "rules_out", "O gateway ficou perto de 460 ms antes e depois das 14h." ],
      [ "dalva", 1, 1, 2, "points_to", "Só a etapa que lê a tabela de cupons ficou lenta. Parece alguém esperando por ela." ],
      [ "gil", 1, 1, 3, "points_to", "A lentidão começou junto com o tráfego da campanha." ],
      [ "dalva", 2, 2, 2, "rules_out", "Ninguém esperava por trava, nem às 14:05, quando o cupom já levava 1190 ms." ],
      [ "elias", 2, 2, 3, "points_to", "As 40 conexões do pool estão em uso, e já há fila." ],
      [ "gil", 2, 2, 3, "rules_out", "Às 14:05 não havia fila, e o cupom já estava lento. A fila veio depois." ],
      [ "bruna", 3, 3, 2, "rules_out", "O commit saiu às 13:58, e a lentidão só começou às 14:02." ],
      [ "dalva", 3, 3, 4, "points_to", "A carga pôs 1,8 milhão de linhas na tabela minutos antes. As estatísticas podem não ter acompanhado." ],
      [ "fernanda", 3, 3, 2, "points_to", "Foram 17 minutos de carga, com um commit só no fim." ],
      [ "bruna", 4, 4, 4, "points_to", "O plano esperava 1 linha e descartou 1800000. A estimativa está velha." ],
      [ "caio", 4, 4, 1, "rules_out", "Há um índice em uso. O problema é que ele escolheu o da campanha e descartou 1,8 milhão de linhas." ],
      [ "gil", 4, 4, 1, "points_to", "Ele filtra o cliente linha por linha. Um índice com as duas colunas resolveria." ],
      [ "dalva", 5, 5, 4, "points_to", "O autovacuum está desligado nesta tabela, então nada roda o ANALYZE sozinho." ]
    ]
  },
  {
    title: "41 clientes foram cobrados duas vezes",
    course: "Rails: filas, Hotwire e arquitetura",
    situation: <<~TEXT,
      Na manhã seguinte a uma promoção, o suporte abriu 41 chamados iguais: um pedido, duas cobranças no cartão. Todas as cobranças repetidas são de pedidos feitos entre 9:10 e 9:25.

      A cobrança roda em um job, e o gateway aceita uma chave de idempotência: duas chamadas com a mesma chave viram uma cobrança só. O código envia essa chave desde o primeiro dia.
    TEXT
    explanation: <<~TEXT,
      A chave de idempotência é criada dentro do perform. Quando o job tenta de novo, o perform roda outra vez e cria outra chave. Para o gateway, são duas cobranças diferentes.

      Isso ficou escondido enquanto o gateway respondia rápido. Naquela manhã ele chegou a levar 14 segundos, e o app desiste em 10. A primeira cobrança foi aceita depois que o app já tinha desistido de esperar, e a nova tentativa cobrou de novo. Tempo esgotado não quer dizer que não aconteceu.

      O log do servidor web mostra um só pedido por cliente. O do worker mostra a segunda execução depois do fim da primeira, com o mesmo job_id: não foram dois workers no mesmo job. As notificações do gateway chegaram depois das duas cobranças, então não causaram nenhuma. E o gateway respeitou as chaves, que eram diferentes.

      A chave precisa ser a mesma em todas as tentativas: derivada do pedido, ou gravada antes da primeira chamada.
    TEXT
    clues: [
      [ "log", "servidor web, pedido 88213", <<~TEXT ],
        09:12:02.871 POST /orders customer=30817 status=201 order=88213
        09:12:02.874 enqueued ChargeJob job_id=5f0c1e7a order=88213
        09:12:02.990 GET  /orders/88213 customer=30817 status=200
        09:12:18.412 POST /webhooks/gateway event=charge.succeeded order=88213 status=200
        09:12:18.655 POST /webhooks/gateway event=charge.succeeded order=88213 status=200
      TEXT
      [ "metric", "tempo de resposta do gateway", <<~TEXT ],
        hora     p50     p99    acima de 10 s
        09:00   0,4 s   1,1 s               0
        09:10   0,9 s  12,6 s              17
        09:15   1,3 s  14,0 s              19
        09:20   0,8 s  11,2 s               5
        09:30   0,4 s   1,2 s               0
      TEXT
      [ "log", "worker de pagamentos", <<~TEXT ],
        09:12:03.114 [worker-2] ChargeJob job_id=5f0c1e7a order=88213 executions=1 start
        09:12:13.121 [worker-2] ChargeJob job_id=5f0c1e7a order=88213 Net::ReadTimeout after 10.0s
        09:12:13.124 [worker-2] ChargeJob job_id=5f0c1e7a order=88213 retry in 3s
        09:12:16.305 [worker-1] ChargeJob job_id=5f0c1e7a order=88213 executions=2 start
        09:12:17.020 [worker-1] ChargeJob job_id=5f0c1e7a order=88213 charged
      TEXT
      [ "log", "painel do gateway, pedido 88213", <<~TEXT ],
        recebida      concluída     valor      situação   chave de idempotência
        09:12:03.150  09:12:15.480  R$ 189,90  aprovada   0b6f2c9e-7d41-4a55-9a0e-51c2f7f3f0aa
        09:12:16.340  09:12:16.990  R$ 189,90  aprovada   e2a94d17-30cb-4f0b-8b62-9c1d0be4775d
      TEXT
      [ "code", "job de cobrança", <<~TEXT ]
        class ChargeJob < ApplicationJob
          retry_on Net::ReadTimeout, wait: 3.seconds, attempts: 5

          def perform(order)
            Gateway.charge(
              amount_cents: order.total_cents,
              customer: order.gateway_customer_id,
              idempotency_key: SecureRandom.uuid
            )

            order.paid!
          end
        end
      TEXT
    ],
    causes: [
      "A pessoa clicou duas vezes e criou dois pedidos",
      "Cada nova tentativa do job chega ao gateway como uma cobrança diferente",
      "Dois workers pegaram o mesmo job ao mesmo tempo",
      "O gateway repetiu a notificação, e o app cobrou de novo",
      "O gateway ignorou a chave de idempotência"
    ],
    actual: 2,
    investigations: {
      "bruna" => { 1 => [ [ 1 ], 4 ], 3 => [ [ 3 ] ], 4 => [ [ 4 ] ], 5 => [ [ 5 ], 2 ] },
      "caio" => { 1 => [ [ 1 ], 1 ], 2 => [ [ 2 ] ], 3 => [ [ 3 ], 2 ] },
      "dalva" => { 3 => [ [ 1, 2, 3 ], 2 ], 5 => [ [ 5 ] ] },
      "elias" => { 1 => [ [ 1 ] ], 3 => [ [ 3 ], 3 ] },
      "fernanda" => { 2 => [ [ 1, 2 ], 5 ], 5 => [ [ 4, 5 ], 2 ] },
      "gil" => { 1 => [ [ 1 ], 4 ] },
      "helena" => { 4 => [ [ 4 ], 5 ] },
      "igor" => { 10 => [ [ 3, 1, 5 ], 2 ] }
    },
    evidences: [
      [ "bruna", 1, 1, 4, "points_to", "Duas notificações de sucesso para o mesmo pedido, com 243 ms entre uma e outra." ],
      [ "gil", 1, 1, 1, "rules_out", "Há um só POST /orders. Dois cliques teriam criado dois pedidos." ],
      [ "fernanda", 2, 2, 2, "rules_out", "A chave existe para o caso de o gateway demorar. A nova tentativa não deveria cobrar de novo." ],
      [ "caio", 3, 3, 2, "points_to", "O job desistiu aos 10 s e rodou de novo 3 s depois. A segunda execução também cobrou." ],
      [ "dalva", 3, 2, 2, "points_to", "O p99 passou de 12 s. O app desiste antes de o gateway responder." ],
      [ "dalva", 3, 3, 3, "rules_out", "A segunda execução começou depois que a primeira já tinha desistido. Não foi ao mesmo tempo." ],
      [ "elias", 3, 3, 3, "points_to", "Duas execuções, em workers diferentes, com o mesmo job_id." ],
      [ "bruna", 4, 4, 5, "rules_out", "As chaves são diferentes. Para o gateway, são duas cobranças, e ele respeitou as duas." ],
      [ "helena", 4, 4, 5, "points_to", "Duas cobranças aprovadas do mesmo pedido, as duas com chave." ],
      [ "fernanda", 5, 5, 2, "points_to", "A chave nasce dentro do perform, com SecureRandom.uuid. Cada execução cria outra." ]
    ]
  },
  {
    title: "O disco do banco foi de 40% a 91% em quatro dias",
    situation: <<~TEXT,
      Na sexta-feira, um alerta avisou que o disco do banco principal passou de 90%. Na segunda ele estava em 40%, onde ficou o ano todo. Se chegar a 100%, o banco para de aceitar escrita.

      Nada parece fora do normal no app: o tráfego é o de sempre, e nenhuma consulta ficou mais lenta. Na segunda à tarde, a equipe de dados terminou uma limpeza de infraestrutura.
    TEXT
    explanation: <<~TEXT,
      A limpeza de segunda-feira desligou a réplica de relatórios, mas o slot de replicação dela continuou no banco principal. Um slot existe para guardar o WAL até a réplica ler. Como ninguém mais lê, o banco guarda tudo, à espera de uma réplica que não volta.

      O disco por diretório mostra que só o pg_wal cresceu, e o slot reports_replica aparece com active = f, segurando 376 GB.

      Os dados e as tabelas ficam em base, que quase não mudou: não foi campanha nem falta de vacuum. O arquivamento não tem nenhuma falha, e os arquivos temporários somam poucos MB.

      Remover o slot com pg_drop_replication_slot libera o WAL no próximo checkpoint. Para não repetir: tirar o slot junto com a réplica, criar um alerta para slot inativo e definir max_slot_wal_keep_size, que por padrão não tem limite.
    TEXT
    clues: [
      [ "log", "arquivos temporários", <<~TEXT ],
        ter 06:00:12 LOG:  temporary file: path "base/pgsql_tmp/pgsql_tmp48213.0", size 6291456
        ter 06:00:12 STATEMENT:  SELECT region, sum(total_cents) FROM orders GROUP BY region ORDER BY 2
        qua 06:00:11 LOG:  temporary file: path "base/pgsql_tmp/pgsql_tmp51877.0", size 6307840
        qui 06:00:14 LOG:  temporary file: path "base/pgsql_tmp/pgsql_tmp55302.0", size 6299648
        sex 06:00:12 LOG:  temporary file: path "base/pgsql_tmp/pgsql_tmp59014.0", size 6316032
      TEXT
      [ "metric", "disco por diretório", <<~TEXT ],
        disco de 740 GB, medido às 9h

        dia       uso    base     pg_wal   outros
        segunda   40%   288 GB      4 GB     4 GB
        terça     53%   288 GB     97 GB     4 GB
        quarta    65%   289 GB    191 GB     4 GB
        quinta    78%   289 GB    286 GB     4 GB
        sexta     91%   289 GB    380 GB     4 GB
      TEXT
      [ "metric", "arquivamento de WAL", <<~TEXT ],
        SELECT archived_count, last_archived_time, failed_count, last_failed_time
        FROM pg_stat_archiver;

         archived_count |  last_archived_time | failed_count | last_failed_time
        ----------------+---------------------+--------------+------------------
                 418236 | sexta, 08:59:41     |            0 |
      TEXT
      [ "code", "mudança de segunda-feira na infraestrutura", <<~TEXT ],
        Desliga a réplica de relatórios

        Os relatórios agora leem do data warehouse. A réplica está sem uso há um mês.

        - resource "database_replica" "reports" {
        -   primary           = database.main.id
        -   size              = "db-8vcpu-32gb"
        -   primary_slot_name = "reports_replica"
        - }
      TEXT
      [ "metric", "slots de replicação", <<~TEXT ]
        SELECT slot_name, active, wal_status,
               pg_size_pretty(pg_wal_lsn_diff(pg_current_wal_lsn(), restart_lsn)) AS retained
        FROM pg_replication_slots;

            slot_name    | active | wal_status | retained
        -----------------+--------+------------+----------
         standby_a       | t      | reserved   | 48 MB
         reports_replica | f      | extended   | 376 GB
      TEXT
    ],
    causes: [
      "Um slot de replicação sem uso está segurando o WAL",
      "Uma tabela muito atualizada inchou por falta de vacuum",
      "Relatórios pesados estão deixando arquivos temporários no disco",
      "O arquivamento de WAL está falhando, e os arquivos se acumulam",
      "Os dados cresceram com uma campanha"
    ],
    actual: 1,
    investigations: {
      "bruna" => { 1 => [ [ 1 ], 5 ], 2 => [ [ 2 ], 4 ], 4 => [ [ 4 ], 1 ] },
      "caio" => { 2 => [ [ 2 ], 4 ] },
      "dalva" => { 1 => [ [ 1 ] ], 2 => [ [ 2 ], 4 ], 3 => [ [ 3 ] ], 4 => [ [ 4 ], 1 ], 5 => [ [ 5 ] ] },
      "elias" => { 1 => [ [ 1 ], 3 ] },
      "gil" => { 2 => [ [ 1, 2 ], 4 ], 3 => [ [ 3 ] ], 5 => [ [ 5 ], 1 ] },
      "helena" => { 1 => [ [ 1 ], 3 ] },
      "igor" => { 1 => [ [ 1 ], 2 ], 2 => [ [ 2 ] ], 5 => [ [ 5 ], 1 ] }
    },
    evidences: [
      [ "helena", 1, 1, 3, "points_to", "Todo dia, às 6h, o mesmo relatório escreve um arquivo temporário no disco." ],
      [ "bruna", 2, 2, 5, "rules_out", "O diretório base, onde ficam os dados, foi só de 288 para 289 GB." ],
      [ "caio", 2, 2, 4, "points_to", "Só o pg_wal cresce, cerca de 94 GB por dia. O WAL não está saindo dali." ],
      [ "dalva", 2, 1, 3, "rules_out", "São 6 MB por dia. O disco cresce perto de 94 GB por dia." ],
      [ "igor", 2, 2, 2, "rules_out", "Uma tabela inchada cresceria em base, que quase não mudou." ],
      [ "dalva", 3, 3, 1, "rules_out", "O WAL está sendo arquivado sem falha. Se algo o segurasse, eu esperava ver isso aqui." ],
      [ "gil", 3, 3, 4, "rules_out", "failed_count é zero, e o último arquivamento acabou de acontecer." ],
      [ "bruna", 4, 4, 1, "points_to", "A réplica saiu na segunda, o dia em que o disco começou a subir, e nada diz que o slot dela saiu junto." ],
      [ "igor", 5, 5, 1, "points_to", "reports_replica está com active = f e segura 376 GB de WAL." ]
    ]
  }
]

now = Time.current

# Uma hora do dia, a partir da ordem da pessoa e do que ela já fez nele. O dia de hoje vai só até agora.
moment = ->(day, person, step) do
  start = day.in_time_zone
  start + ([ day.next_day.in_time_zone, now ].min - start) * (0.35 + person * 0.06 + step * 0.004)
end

Practice::Incident.transaction do
  incidents.each_with_index do |data, weeks_ago|
    incident = Practice::Incident.find_or_create_by!(title: data[:title]) do |new_incident|
      new_incident.assign_attributes(
        situation: data[:situation], explanation: data[:explanation],
        published_on: Date.current.beginning_of_week - weeks_ago.weeks,
        course_id: (Learning.course_by_title(data[:course])&.id if data[:course])
      )
      data[:clues].each.with_index(1) do |(kind, title, body), position|
        new_incident.clues.build(kind:, title:, body:, position:)
      end
      data[:causes].each.with_index(1) do |description, position|
        new_incident.causes.build(description:, position:, actual: position == data[:actual])
      end
    end

    members = data[:investigations].transform_keys { Identity.profile_by_email("#{it}.membro@example.com").id }
    # Uma vez por incidente: rodar de novo no meio da semana não acrescenta os dias que passaram.
    next if incident.investigations.exists?(user_id: members.keys)

    members.each_with_index do |(user_id, days), person|
      days = days.transform_keys { incident.published_on + (it - 1) }.select { |day, _| day.in_time_zone <= now }
      next if days.empty?

      investigation = incident.investigations.create!(user_id:, created_at: moment.(days.keys.first, person, 0))
      days.each do |day, (clues, cause)|
        clues.each_with_index do |clue, step|
          investigation.clue_openings.create!(clue: incident.clues[clue - 1], created_at: moment.(day, person, step))
        end
        next unless cause

        cause = incident.causes[cause - 1]
        at = investigation.diagnosed_at || moment.(day, person, clues.size)
        investigation.update!(cause:, first_cause: investigation.first_cause || cause, diagnosed_at: at,
          result_seen_at: (at if at >= incident.closes_at))
      end

      name = data[:investigations].keys[person]
      data[:evidences].select { |writer, *| writer == name }.each_with_index do |(_, day, clue, cause, stance, body), step|
        day = incident.published_on + (day - 1)
        next if day.in_time_zone > now

        # Depois das pistas e do palpite do dia.
        investigation.evidences.create!(clue: incident.clues[clue - 1], cause: incident.causes[cause - 1], stance:, body:,
          created_at: moment.(day, person, 5 + step))
      end
    end
  end
end
