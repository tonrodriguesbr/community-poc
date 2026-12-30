# Bastidores do sistema

[Voltar ao mapa geral](README.md)

## 1. Módulos e dependências

Cada linha é uma chamada à API pública.

```mermaid
flowchart TD
    APP["Aplicação<br/>layout, Início"]
    L["Learning<br/>cursos, gestão, progresso, decisões no vídeo"]
    C["Community<br/>perguntas, respostas, espaço geral, fórum do curso"]
    R["Practice<br/>incidente da semana"]
    I["Identity<br/>conta, sessão, papel, apresentação e interesses"]
    P["Platform<br/>classes base, componentes visuais, Markdown"]

    APP --> L
    APP --> C
    APP --> R
    APP --> I
    C --> L
    C --> I
    R --> L
    R --> I
    L --> I
    I --> P

    classDef app fill:#f3f1eb,stroke:#0f1114,color:#0f1114
    classDef mod fill:#2747d6,stroke:#2747d6,color:#f3f1eb
    classDef base fill:#c2a060,stroke:#0f1114,color:#0f1114
    class APP app
    class L,C,R mod
    class I,P base
```

Todos dependem de `Platform`; o diagrama mostra só uma linha para não poluir. As pastas de cada módulo estão no [ROADMAP.md](../../ROADMAP.md#estrutura-de-pastas).

## 2. API pública e eventos

É o que um módulo pode usar do outro. Os nomes podem mudar na implementação; a divisão de responsabilidades, não.

| Módulo | Chamada | Para quê |
|---|---|---|
| `Identity` | `Identity::Authentication` | Exigir login nos controllers dos outros módulos. Todas as ações exigem login; `allow_unauthenticated_access only:` abre exceções. Dá ao controller `authenticated?`, `current_user_id` e `current_profile` (um `Identity::Profile`). `without_session_renewal only:` marca as ações que a página pede sozinha, que não contam como uso da sessão. No navegador, o controller `identity--session` mantém a página, com um aviso, quando a sessão acaba; `refuse_token` completa o contrato no servidor |
| `Identity` | `user_id_for_session(session_id)` | De quem é a sessão, ou nulo se ela acabou. Não a renova. Usada só pela conexão do tempo real, na aplicação |
| `Identity` | `profiles(ids)` | Nome, o que faz e em que trabalha agora, em lote. Nunca traz o e-mail nem o tempo por semana. Cada `Identity::Profile` também dá as iniciais e o primeiro nome. Não garante a ordem e não traz contas que não existem |
| `Identity` | `profile_by_email(email)` | O perfil da conta com esse e-mail, ou nulo. Usada só pelo seed, para achar os instrutores e os membros fictícios |
| `Identity` | `topics` | Lista fixa de assuntos, para interesses, cursos e conversas. Cada `Identity::Topic` tem a `key`, que as tabelas guardam, e o `name`, que as telas mostram |
| `Identity` | `preferences(user_id)` | Um `Identity::Preferences` com os assuntos que a pessoa quer aprender, os em que pode ajudar e o tempo por semana, com `short_on_time?` para menos de 1 hora, e a etapa do primeiro acesso para lembrar (`pending_step`), nula se não falta nenhuma ou se o aviso foi encerrado. Sem conta com esse ID, vem tudo vazio. Usada só para montar a tela da própria pessoa |
| `Identity` | `admin?(user_id)` | Liberar a criação de cursos e o acesso a todos eles. Falso para nulo e para conta que não existe |
| `Identity` | `search_profiles(term)` | Admin busca quem será instrutor: até 10 perfis, por parte do nome ou pelo e-mail inteiro. Vazio com menos de 2 letras (`SHORTEST_SEARCH`). Quem chama confere se é admin |
| `Learning` | `courses(ids)` | Título de cada curso e se está publicado, em lote, para o link nos incidentes. Não garante a ordem e não traz cursos que não existem |
| `Learning` | `lessons(ids)` | Título e curso de cada aula, se ela tem vídeo e qual (`external_video_id`, nulo na de texto), em lote. Não garante a ordem e não traz aulas que não existem nem as arquivadas: para os outros módulos, uma aula arquivada é como uma que não existe |
| `Learning` | `course_by_title(title)` | O curso com esse título, ou nulo. Usada só pelo seed, porque o ID de um curso muda de um banco para outro |
| `Learning` | `course_accessible?(user_id:, course_id:)` | Regra única de acesso a aulas, decisões no vídeo, discussões e fórum: matriculados, instrutores do curso e admin. Não vale para o espaço geral, que só exige login |
| `Learning` | `instructor_ids(course_id)` | Selo Instrutor nas respostas |
| `Learning` | `lesson_by_title(title)` | A aula com esse título, ou nada. Também não acha uma arquivada. Só para o seed |
| `Learning` | `minute(seconds)` | O segundo do vídeo como texto: `12:34` ou `1:02:30` |
| `Learning` | `course_ids_of(user_id)` | Os cursos em que a pessoa é matriculada ou instrutora. O admin tem acesso a todos, mas aqui só vêm os dele: é o que monta as conversas do Início |
| `Learning` | `manages_courses?(user_id)` | Se a pessoa é admin ou ensina em algum curso, para o menu mostrar "Gestão" |
| `Learning` | `continue_watching(user_id)` | Início: a aula onde a pessoa parou, o segundo salvo, o lugar da aula no curso e quais estão concluídas, no curso em andamento com a atividade mais recente. As arquivadas não contam. Nulo se não houver |
| `Learning` | `suggested_courses(user_id)` | Início: até 2 cursos publicados, primeiro os dos assuntos que a pessoa quer aprender e, em cada grupo, na ordem do catálogo. Sem os que ela já fez, faz ou ensina |
| `Learning` | `activity_counts(user_id:, days:)` | Mapa do Início: `{ Date => Integer }` com as aulas concluídas e as decisões respondidas em cada dia de um intervalo de datas, no fuso do app. Só traz os dias em que há algo |
| `Learning` | `activities(user_id:, day:)` | O que a contagem de um dia soma, um `Learning::Activity` por item: o tipo (`:completed_lesson` ou `:answered_decision`), o ID e o título da aula, se ela foi arquivada e o segundo da decisão, nulo se ela não vale mais. A frase é da tela |
| `Community` | `relevant_questions(user_id:, limit: 3)` | Início: conversas dos cursos da pessoa e do espaço geral. Cada `Community::RelevantQuestion` traz o ID, o começo do texto, o curso ou assunto, quantas respostas tem e o motivo (`:answered_you`, `:current_lesson`, `:can_help`, `:wants_to_learn`, `:unanswered` ou `:recent`); a frase é da tela |
| `Community` | `activity_counts(user_id:, days:)` | Mapa do Início, na mesma forma de `Learning`: conversas e perguntas de aula abertas, e as de outras pessoas respondidas, uma vez por dia. Só as que passam por `Learning.course_accessible?` |
| `Community` | `activities(user_id:, day:)` | Um `Community::Activity` por item daquele dia: o tipo (`:answered_question` ou `:asked_question`), o ID e o começo do texto da conversa |
| `Practice` | `weekly_incident(user_id)` | Início: incidente a mostrar, se é o desta semana, em que ponto a pessoa está, quantas pistas já saíram, quantas ela abriu, o dia da próxima (`next_clue_on`, nulo se todas saíram) e se ele vem antes dos cursos (`comes_first`), para quem tem menos de 1 hora e não deu palpite. Nunca a causa real nem a explicação. Nulo se não houver |
| `Practice` | `revealed_incident(user_id)` | Início: o ID e o título do incidente mais novo em que a pessoa deu palpite, cuja causa saiu e que ela ainda não foi ver. Nada da causa. Nulo se não houver |
| `Practice` | `activity_counts(user_id:, days:)` | Mapa do Início, na mesma forma de `Learning`: incidentes em que a pessoa abriu uma pista, publicou uma evidência, deu o primeiro palpite ou o diagnóstico, uma vez por dia |
| `Practice` | `activities(user_id:, day:)` | Um `Practice::Activity` por item daquele dia: o tipo (`:investigated_incident` ou `:diagnosed_incident`), o ID e o título. Nunca a causa real nem a escolhida |

**Eventos:** nenhum por enquanto, porque nenhum módulo precisa reagir a outro que não o conhece. Se um fluxo passar a precisar, siga a regra 4 do [ROADMAP](../../ROADMAP.md#regras) e liste o evento aqui.

`Learning` e `Community` não sabem que `Practice` existe. Se `weekly_incident` ou `revealed_incident` falhar, o Início aparece sem o bloco dela, e o erro vai para o log.

**Travas em `Learning`:** quem muda o que um aluno pode estar fazendo trava as linhas nesta ordem: curso, matrículas em andamento, aulas. Concluir uma aula trava a matrícula, a aula e depois o progresso, na mesma ordem, para um não esperar pelo outro. A trava da aula, ao concluir ou salvar a posição, é compartilhada (`FOR SHARE`): os alunos não esperam uns pelos outros, só por quem arquiva a aula naquele instante. Remover, arquivar e restaurar uma aula seguem a ordem inteira. Matricular, publicar, arquivar o curso e apagar um rascunho travam o curso.

**Rascunho apagado:** as perguntas feitas nele ficam em `community_questions`, sem aparecer em nenhuma tela: `Learning` não conhece `Community`, e o acesso a elas depende de um curso que não existe mais.

**Ordem do curso:** quem muda a ordem envia o item e o que fica depois dele, e não a lista inteira. Com o curso travado, o servidor põe um antes do outro e numera a lista de novo, contando também as arquivadas, para nenhuma posição se repetir. Assim, duas mudanças ao mesmo tempo valem as duas. Se a referência não está mais naquele módulo, nada muda, e a resposta (422) traz a ordem atual.

**Mapa do Início:** não há tabela de histórico. Cada módulo conta pelas datas que já grava, e a contagem e a lista de um dia saem das mesmas consultas, para nunca divergirem. A aplicação chama cada módulo em separado, com `isolated`: uma falha tira só a parte dele e vai para o log. `HeatMap`, em `Platform`, soma as contagens e divide em semanas, meses e tons, sem saber o que elas contam.

## 3. Dados

As referências entre módulos guardam só o ID, sem associação do Active Record. No diagrama, elas aparecem como linhas tracejadas.

```mermaid
erDiagram
    identity_users {
        bigint id PK
        string name
        string email
        string password_digest "hash da senha, nunca a senha"
        string role "member ou admin; só muda pelo console"
        string headline "o que faz; opcional, até 60 caracteres"
        string current_work "opcional, até 140 caracteres"
        string weekly_time "under_1h, from_1h_to_3h, over_3h; opcional; só a própria pessoa vê"
        datetime onboarding_closed_at "concluiu a última etapa ou dispensou o aviso"
        datetime created_at "quando criou a conta"
        datetime updated_at
    }
    identity_sessions {
        bigint id PK
        bigint user_id FK
        datetime created_at
        datetime updated_at
    }
    identity_interests {
        bigint id PK
        bigint user_id FK
        string topic
        string kind "learn ou help"
    }
    learning_courses {
        bigint id PK
        string title
        string topic "opcional, para a sugestão; a partir do M2"
        text description
        string status "draft, published, archived"
        uuid submission_token "do formulário que o criou; opcional"
    }
    learning_course_instructors {
        bigint id PK
        bigint course_id FK
        bigint user_id
    }
    learning_sections {
        bigint id PK
        bigint course_id FK
        string title
        int position
        uuid submission_token "do formulário que o criou; opcional"
    }
    learning_lessons {
        bigint id PK
        bigint section_id FK
        string title
        string kind "video ou text"
        string external_video_id "só em vídeo; ID no provedor"
        string external_video_author "só em vídeo; canal, para o crédito"
        text body "só em texto; Markdown, como foi escrito"
        int position
        uuid submission_token "do formulário que a criou; opcional"
        datetime archived_at "vazio na aula ativa"
    }
    learning_enrollments {
        bigint id PK
        bigint user_id
        bigint course_id FK
        datetime completed_at
    }
    learning_lesson_progresses {
        bigint id PK
        bigint user_id
        bigint lesson_id FK
        int position_seconds
        datetime completed_at
    }
    community_questions {
        bigint id PK
        bigint user_id
        bigint lesson_id "vazio no espaço geral"
        bigint course_id "copiado da aula; vazio no espaço geral"
        string topic "só no espaço geral"
        int video_second "opcional, só com aula"
        string external_video_id "de que vídeo é o minuto"
        text body "Markdown, como foi escrito"
        bigint accepted_answer_id FK "vazio até aceitar"
        datetime edited_at "vazio se nunca mudou"
    }
    community_answers {
        bigint id PK
        bigint question_id FK
        bigint user_id
        text body "Markdown, como foi escrito"
        datetime edited_at "vazio se nunca mudou"
    }
    learning_decision_points {
        bigint id PK
        bigint lesson_id FK
        string external_video_id "de que vídeo é; só vale para ele"
        int video_second
        text question
        datetime archived_at
        uuid submission_token UK
    }
    learning_decision_options {
        bigint id PK
        bigint decision_point_id FK
        string body
        int position
    }
    learning_decision_answers {
        bigint id PK
        bigint decision_point_id FK
        bigint decision_option_id FK
        bigint user_id
    }
    practice_incidents {
        bigint id PK
        string title
        text situation
        text explanation "só com o resultado"
        date published_on "segunda-feira"
        bigint course_id "opcional"
    }
    practice_clues {
        bigint id PK
        bigint incident_id FK
        string kind "log, metric, explain, code"
        string title
        text body
        int position "o dia: 1 é segunda, 5 é sexta"
    }
    practice_causes {
        bigint id PK
        bigint incident_id FK
        string description
        boolean actual "a causa real"
        int position
    }
    practice_investigations {
        bigint id PK
        bigint incident_id FK
        bigint user_id
        bigint cause_id FK "o palpite atual ou o diagnóstico"
        bigint first_cause_id FK "o primeiro palpite"
        datetime diagnosed_at "do primeiro palpite ou do diagnóstico"
        datetime result_seen_at "vazio até a pessoa ver o resultado"
    }
    practice_clue_openings {
        bigint id PK
        bigint investigation_id FK
        bigint clue_id FK
        datetime created_at "dá a ordem"
    }
    practice_evidences {
        bigint id PK
        bigint investigation_id FK "diz quem escreveu"
        bigint clue_id FK
        bigint cause_id FK
        string stance "points_to, rules_out"
        text body
    }

    identity_users ||--o{ identity_sessions : abre
    identity_users ||--o{ identity_interests : declara
    learning_courses ||--|{ learning_course_instructors : tem
    learning_courses ||--o{ learning_sections : tem
    learning_sections ||--o{ learning_lessons : tem
    learning_courses ||--o{ learning_enrollments : recebe
    learning_lessons ||--o{ learning_lesson_progresses : registra
    community_questions ||--o{ community_answers : recebe
    community_answers |o--o| community_questions : aceita
    learning_lessons ||--o{ learning_decision_points : pausa
    learning_decision_points ||--|{ learning_decision_options : oferece
    learning_decision_points ||--o{ learning_decision_answers : recebe
    learning_decision_options ||--o{ learning_decision_answers : escolhida
    practice_incidents ||--|{ practice_clues : tem
    practice_incidents ||--|{ practice_causes : tem
    practice_incidents ||--o{ practice_investigations : recebe
    practice_causes ||--o{ practice_investigations : escolhida
    practice_causes ||--o{ practice_investigations : "primeiro palpite"
    practice_investigations ||--o{ practice_clue_openings : registra
    practice_clues ||--o{ practice_clue_openings : aberta
    practice_investigations ||--o{ practice_evidences : escreve
    practice_clues ||--o{ practice_evidences : ligada
    practice_causes ||--o{ practice_evidences : "apontada ou descartada"

    identity_users ||..o{ learning_course_instructors : ensina
    identity_users ||..o{ learning_enrollments : faz
    identity_users ||..o{ learning_lesson_progresses : avanca
    learning_lessons |o..o{ community_questions : gera
    learning_courses |o..o{ community_questions : agrupa
    identity_users ||..o{ community_questions : pergunta
    identity_users ||..o{ community_answers : responde
    identity_users ||..o{ learning_decision_answers : decide
    identity_users ||..o{ practice_investigations : investiga
    learning_courses |o..o{ practice_incidents : relaciona
```

Toda tabela tem `created_at` e `updated_at`, preenchidos pelo Rails. O diagrama só os mostra em `Identity` e onde uma regra depende deles.

`password_digest` é o nome que o `has_secure_password` do Rails espera. Guarda o hash da senha, que não permite recuperar a original.

`learning_lessons.external_video_id` guarda o ID do vídeo no provedor, hoje sempre o YouTube. O nome é genérico para a coluna continuar valendo se o provedor mudar. Se dois provedores conviverem, entra uma coluna que diga qual é o de cada aula.

`learning_lessons.external_video_author` guarda o nome do canal, para a página da aula dar o crédito mesmo quando o player não carrega. Uma restrição `CHECK` exige o ID e o canal na aula de vídeo, e o texto na aula de texto.

`learning_lessons.archived_at` tira a aula do curso sem apagar o progresso de ninguém. `Course#lessons` traz só as ativas; `Section#lessons` traz todas, porque remover um módulo leva também as arquivadas. Um módulo não tem estado: sem aula ativa, os alunos não o veem.

Restaurar uma aula reabre as matrículas concluídas com ela já arquivada (`completed_at` depois de `archived_at`) por quem não a fez. Uma aula nova, posta e arquivada depois da conclusão, não reabre ninguém.

`community_questions.accepted_answer_id` tem chave estrangeira, porque as duas tabelas são de `Community`. Se a resposta for apagada, o campo volta a ser nulo. Se a conversa for apagada, as respostas dela saem junto.

`community_questions.course_id` repete um dado de `Learning` para dizer a qual fórum a pergunta pertence sem consultar cada aula. É seguro porque uma aula nunca muda de curso, só de módulo dentro dele.

Uma linha de `community_questions` é uma pergunta de aula ou uma conversa do espaço geral. Uma restrição `CHECK` no banco garante que seja só uma das duas: ou tem `lesson_id` e `course_id`, sem `topic`; ou tem só `topic`, sem aula, curso nem minuto. A mesma tabela serve às duas porque respostas, resposta aceita e tempo real são iguais. Toda leitura ou mudança de uma pergunta de aula passa antes por `Learning.course_accessible?`, também para quem a escreveu.

`community_questions.external_video_id` diz de que vídeo é o `video_second`, porque uma aula pode trocar de vídeo. O minuto só é link se for do vídeo que a aula tem agora. Nulo com minuto é um vídeo desconhecido, e o minuto aparece sem link. Uma restrição `CHECK` só o aceita com minuto.

`topic` guarda a `key` de um assunto da lista de `Identity.topics`, conferido no model de cada módulo. A lista fica no código; vira tabela só se alguém precisar editá-la pela tela. O assunto do curso é escolhido no formulário dele.

Ser instrutor é um vínculo em `learning_course_instructors`, não um papel em `identity_users`. A exigência de pelo menos um instrutor por curso é conferida em `Learning`, porque o banco não garante isso sozinho. Quem retira um instrutor trava o curso antes de contar os que restam.

Índices únicos que evitam duplicação:

| Tabela | Colunas |
|---|---|
| `identity_users` | `email` |
| `identity_interests` | `user_id`, `topic`, `kind` |
| `learning_courses`, `learning_sections`, `learning_lessons`, `learning_decision_points` | `submission_token`, em cada tabela |
| `learning_course_instructors` | `course_id`, `user_id` |
| `learning_enrollments` | `user_id`, `course_id` |
| `learning_lesson_progresses` | `user_id`, `lesson_id` |
| `community_questions` | `user_id`, `topic`, `md5(body)` |
| `community_questions` | `user_id`, `lesson_id`, `external_video_id`, `video_second`, `md5(body)`, só onde há aula; duas sem minuto contam como iguais |
| `community_answers` | `question_id`, `user_id`, `md5(body)` |
| `learning_decision_points` | `lesson_id`, `external_video_id`, `video_second`, só onde `archived_at` é nulo |
| `learning_decision_answers` | `decision_point_id`, `user_id` |
| `practice_incidents` | `published_on` |
| `practice_clues` | `incident_id`, `position` |
| `practice_causes` | `incident_id`, só onde `actual` é verdadeiro |
| `practice_investigations` | `incident_id`, `user_id` |
| `practice_clue_openings` | `investigation_id`, `clue_id` |
| `practice_evidences` | `investigation_id`, `clue_id`, `cause_id` |

`submission_token` é criado pelo servidor ao abrir um formulário de criação. Um reenvio, por clique duplo ou depois de uma resposta perdida, encontra a linha que já existe e a atualiza com o que foi enviado por último.

Os índices com "só onde" são parciais: valem apenas para as linhas que atendem à condição. Assim, uma decisão arquivada não ocupa o minuto, e um incidente nunca tem duas causas reais. Ter pelo menos uma causa real é conferido no model.

## 4. Salvar o progresso do vídeo (M1)

```mermaid
sequenceDiagram
    actor A as Aluno
    participant S as Stimulus (player)
    participant Y as Player do YouTube
    participant L as Learning
    participant DB as PostgreSQL

    A->>L: Abre a aula
    L->>DB: Busca a posição salva
    L-->>S: HTML com ID do vídeo e posição
    S->>Y: Carrega no minuto salvo

    loop A cada 10 s, ao pausar ou ao sair
        S->>Y: Pergunta o tempo atual
        S->>L: Envia a posição, a última que a página conhecia e o ID do vídeo
        alt A aula tem outro vídeo agora
            L-->>S: Recusa
            S-->>A: Avisa que o vídeo mudou e para de enviar
        else A página partiu de um ponto a mais de 30 s do que está salvo
            L-->>S: Recusa e devolve a posição salva
            S->>Y: Pula para ela
        else
            L->>DB: Atualiza o progresso
        end
    end

    Y-->>S: Vídeo terminou
    S->>L: Conclui a aula
    L->>DB: Grava completed_at, se estiver vazio
    L-->>A: Turbo Stream: progresso
```

Se o envio falhar, o vídeo continua e a próxima tentativa corrige. Concluir de novo não muda a data original.

- **Aba esquecida:** a recusa impede que uma página aberta há dias apague o avanço feito em outro aparelho.
- **Vídeo trocado com a aula aberta:** a recusa (412) vem antes da comparação das posições, para o vídeo antigo não pular para outro ponto. Quem troca o vídeo trava a aula, e nenhuma posição do antigo é gravada depois.
- **Sessão encerrada com a aula aberta:** o vídeo continua e a página avisa que nada está sendo salvo, com o link para entrar em outra aba. Nem o fim do vídeo nem "Concluir aula" saem da página: a aula fica por concluir, e o botão funciona depois de entrar.
- **Fim do vídeo:** conclui a aula e volta a posição para o início, onde ela abre da próxima vez. O botão conclui sem mexer na posição.
- **Duas últimas aulas concluídas ao mesmo tempo:** a conclusão trava a matrícula, para uma enxergar a outra e o curso ficar concluído.
- **Abrir não grava nada:** só há envio depois que o vídeo toca. As páginas com progresso saem com `Cache-Control: no-store` e fora do cache do Turbo, para voltar pelo navegador não reabrir a aula no segundo antigo.

## 5. Discussão em tempo real (M3)

```mermaid
sequenceDiagram
    actor A as Aluno na aula
    participant L as Learning
    participant C as Community
    participant I as Identity
    actor B as Quem responde

    A->>L: Abre a aula
    L-->>A: Página com vídeo e Turbo Frame vazio
    A->>C: O frame pede a discussão
    alt Community responde
        C->>L: A pessoa tem acesso ao curso desta aula?
        L-->>C: Sim
        C->>I: Busca nomes em lote
        I-->>C: Nomes
        C->>L: Quem são os instrutores do curso?
        L-->>C: IDs, para o selo Instrutor
        C-->>A: Perguntas e respostas
        A->>C: Assina o canal da aula
        B->>C: Envia uma resposta
        C-->>B: Resposta publicada
        C-->>A: Aviso de que algo mudou, sem conteúdo
        A->>C: Busca as respostas com a própria sessão
        C-->>A: Só os blocos da pergunta e das respostas
    else Community falha
        C-->>A: Aviso: discussão indisponível
        Note over A,L: O vídeo e o progresso continuam
    end
```

O Turbo Frame vem de `app/views/slots/_lesson_discussion.html.erb`, na aplicação principal. A página da aula só abre o espaço e não conhece a rota de `Community`. Dentro dele, a lista, a pergunta aberta e os formulários trocam só o bloco, e o vídeo não para. O ID do bloco diz ao servidor que o pedido veio da aula. O fórum chega às outras telas de `Learning` do mesmo jeito:

Os blocos do fórum só aparecem quando chegam com algo dentro. Eles se pedem sozinhos: não renovam a sessão nem mudam para onde o login leva a pessoa. Sem acesso ao curso, respondem 403 sem conteúdo.

| Arquivo em `slots/` | Onde aparece | O que mostra |
|---|---|---|
| `_lesson_ask` | Aula de vídeo, junto de "Concluir aula" | "Perguntar sobre 6:34". É só um botão, sem pedido ao servidor, e aparece com o vídeo e a discussão prontos |
| `_course_forum` | Página do curso | Duas conversas e o link para o fórum |
| `_forum_waiting` | Catálogo, em cada curso a que a pessoa tem acesso | Quantas pessoas esperam ajuda |
| `_forum_unanswered_count` | Gestão de cursos, em cada curso publicado ou arquivado | Quantas perguntas estão sem resposta, com o link para o fórum filtrado; sem nenhuma, só o link para o fórum |

Se `Community` falhar, o bloco não aparece, e o catálogo, a página do curso e a Gestão de cursos continuam funcionando.

`Community` confere o acesso em toda requisição, também ao publicar uma resposta. Sem acesso, não mostra nada da discussão: nem conversas, nem avisos, nem contagem.

No espaço geral, a página é de `Community`, sem Turbo Frame nem chamada a `course_accessible?`: basta estar logado. As consultas dele filtram as perguntas sem curso, para nenhuma pergunta de aula aparecer a quem não tem acesso. As respostas em tempo real usam o canal da conversa aberta.

**Tempo real:**

- **Conexão:** `ApplicationCable::Connection`, na aplicação, só aceita quem tem sessão. O canal é o `Turbo::StreamsChannel`, do `turbo-rails`, com nome assinado pelo servidor.
- **Aviso:** sai depois do commit de qualquer mudança: resposta nova, texto editado, resposta aceita ou algo apagado. Leva só o ID da conversa. Se o envio falhar, a resposta continua gravada, e o erro vai para o log.
- **Busca:** a página pede os blocos quando recebe o aviso, quando a conexão abre, cai ou é recusada e quando a aba volta a ficar visível, porque o canal não guarda o que saiu enquanto ela estava fora. São dois, o da conversa e o das respostas, cada um com o próprio pedido. O formulário fica entre eles, fora de ambos, para o texto e o foco não mudarem.
- **Ordem das travas:** quem aceita ou apaga uma resposta trava antes a conversa, como quem a apaga. Em ordens diferentes, duas ações ao mesmo tempo ficariam uma à espera da outra. Quem chega depois de a conversa ser apagada recebe 404.
- **Na aula:** a lista de perguntas assina o canal da aula, e a pergunta aberta, o dela. Toda mudança em uma pergunta avisa os dois.
- **Erro na busca:** o que estava à vista fica. Na abertura da aula, ou em um clique, o espaço da discussão mostra "A discussão não está disponível agora."
- **Acesso perdido com a discussão aberta:** a busca responde 403 com o aviso, no lugar das perguntas e das respostas.
- **Conversa apagada:** a busca responde 404 com o aviso, que entra no lugar da conversa. O bloco das respostas fica vazio.
- **Sessão:** nem a busca nem a conexão renovam os 7 dias. Sem sessão, a página mantém as respostas e o texto e mostra um aviso.
- **Cookies trocados com a página aberta:** com sessão válida, um envio recusado pelo código do formulário volta com um código novo, e a página envia de novo, sem perder o texto.
- **Um só processo:** o adaptador é o `async`, em memória.

Ao clicar em `12:34`, a discussão dispara o evento `video:seek` no navegador, com `detail.seconds` e `detail.videoId`, e o player de `Learning` escuta. Ele rola a página até o vídeo, a não ser que esteja pequeno ao lado. Se ele toca outro vídeo, avisa que o vídeo da aula mudou, sem pular. O caminho contrário é `video:time`: o player o responde na hora, com `detail.seconds`, `detail.label` e `detail.videoId`, que a pergunta envia junto com o minuto, e avisa por `video:availability` quando a resposta pode ter mudado. Sem vídeo, ninguém responde, e a página não oferece a marcação.

Três eventos cuidam da ida e da volta, sempre em `document`. `video:seek` pode levar `detail.back`, o texto do caminho de volta: se a página precisou rolar até o vídeo, o player mostra um botão com ele e, no clique, dispara `video:back`, para quem pediu o trecho trazer a página de volta. `video:moved-on` avisa que a volta não vale mais, e o player tira o botão. `video:leave` avisa que a página vai para longe do vídeo: ele pausa, a não ser que fique pequeno ao lado.

No fórum do curso não há player, então a etiqueta é um link para a aula naquele minuto, com `?segundo=754`. `Community` pode apontar para uma rota de `Learning`, porque já depende dele.

## 6. Incidente da semana (M2)

```mermaid
sequenceDiagram
    actor A as Pessoa
    participant P as Practice
    participant DB as PostgreSQL
    participant L as Learning
    participant I as Identity

    A->>P: Abre o incidente
    P->>DB: Busca o incidente já publicado e a investigação
    P-->>A: Situação, títulos das pistas que já saíram, o dia das outras e causas possíveis

    loop Cada pista que já saiu
        A->>P: Abre a pista
        P->>DB: Cria a investigação, se for a primeira ação
        P->>DB: Registra a abertura, sem duplicar
        P-->>A: Turbo Stream com o conteúdo
    end

    alt Na semana do incidente
        A->>P: Dá ou troca o palpite
        P->>DB: Trava a investigação, confere a semana e grava o atual e o primeiro
        P-->>A: Turbo Stream com o palpite marcado e, no primeiro, o quadro de evidências
        opt Liga uma pista a uma causa
            A->>P: Publica a evidência
            P->>DB: Trava, confere palpite, semana e pista aberta, e grava sem duplicar
            P->>I: profiles, para o nome de quem escreveu
            P-->>A: Turbo Stream com o formulário vazio e o quadro
        end
    else Depois da semana, sem palpite
        A->>P: Escolhe uma causa
        P-->>A: Página de confirmação, sem gravar nada
        A->>P: Confirma o diagnóstico
        P->>DB: Trava, confere a semana e grava, se ainda não havia um
    end

    A->>P: Abre o incidente, com a semana encerrada
    P->>DB: Marca o resultado como visto
    P->>DB: Conta causas escolhidas, pistas abertas e quem mudou de palpite
    opt Tem curso relacionado
        P->>L: courses, para o título e se está publicado
    end
    P-->>A: Resultado, com o quadro só para ler
```

- **Publicação sem job:** um incidente está publicado quando `published_on` já chegou, em `America/Sao_Paulo`. Basta a consulta.
- **Uma pista por dia, também sem job:** `position` vai de 1 a 5, com um `CHECK`, e a pista sai em `published_on` mais `position - 1` dias. Uma coluna com a data poderia contradizer `published_on`. O model exige as 5.
- **Nada vaza antes da hora:** o conteúdo da pista fechada, o tipo e o título da que ainda não saiu, a causa real e a explicação só saem do servidor quando a pessoa tem direito a eles. Esconder com CSS não basta.
- **Fim da semana, também sem job:** a causa real sai quando `published_on` mais 7 dias chega. `Investigation#result` e `#related_course` não devolvem nada antes disso, e as telas só leem o caso por `Investigation`. Vale para todos, também para o admin.
- **Palpite e diagnóstico em endereços separados:** `/palpite` grava o que pode mudar, e `/diagnostico`, o definitivo. Com um só endereço, um palpite enviado às 23:59 de domingo e recebido à meia-noite viraria definitivo sem confirmação. Cada um confere a semana com a investigação travada; o que não vale dá 422 e não grava nada.
- **Contagens:** entram as investigações com palpite ou diagnóstico, e as pistas abertas até a pessoa ver o resultado (`result_seen_at`). Depois, todas aparecem e nada mais é registrado. Com menos de 5 pessoas, o model não devolve contagem nenhuma. Quem mudou de palpite sai de `first_cause_id` e `cause_id`, só entre quem respondeu na semana.
- **Resultado visto:** abrir o incidente com o resultado grava `result_seen_at`, e é isso que tira o aviso do Início. O Turbo busca um link quando o mouse passa sobre ele e reaproveita a resposta no clique, então todo link para um incidente, ou que possa redirecionar a um, como "Editar" em uma evidência, leva `data-turbo-prefetch="false"`: a busca marcaria como visto o que a pessoa não abriu.
- **Quadro de evidências:** `Investigation#board` não devolve nada a quem não respondeu, nem a quantidade. Publicar sem palpite dá 403; pista não aberta, causa de outro incidente ou semana encerrada, 422. Os nomes vêm de `Identity.profiles`, em lote.
- **Mudar uma evidência:** `Evidence#edit` e `#remove` conferem quem escreveu; para qualquer outra pessoa, 403. A edição passa pela mesma trava e pela mesma semana de quem publica. Apagar tira a linha do banco, também da contagem do mapa.
- **Reenvio de uma evidência:** com o mesmo conteúdo, devolve a que já existe, sem erro. Com outro, dá 422: a pessoa já ligou aquela pista àquela causa.
- **Enquanto a pessoa escreve:** abrir uma pista troca só a opção dela no formulário, e trocar o palpite não toca nele. Em uma falha do servidor, sem rede ou com a sessão encerrada, o Stimulus impede o Turbo de trocar a página, e a frase fica.
- **Pista ou causa de outro incidente:** é recusada pelo model.

## 7. Decida antes de ver (M5)

```mermaid
sequenceDiagram
    actor A as Aluno
    participant S as Stimulus (player)
    participant Y as Player do YouTube
    participant L as Learning
    participant DB as PostgreSQL

    A->>L: Abre a aula
    L->>DB: Busca as decisões ativas do vídeo atual e as respostas da pessoa
    L-->>S: HTML com minutos e perguntas pendentes

    loop Enquanto o vídeo toca
        S->>Y: Pergunta o tempo atual
        opt Passou por uma decisão pendente
            S->>Y: Pausa
            S-->>A: Mostra a pergunta
        end
    end

    alt Pula
        A->>S: Clica em pular
    else Escolhe
        A->>L: Envia a opção e o resumo da pergunta que a página mostrava
        L->>L: Confere a matrícula, se a decisão ainda vale e se o texto é o mesmo
        L->>DB: Cria o progresso da aula, se não havia
        L->>DB: Grava, com índice único contra duplicação
        L->>DB: Conta as escolhas por opção
        L-->>A: Turbo Stream com a divisão
        A->>S: Clica em continuar
    end
    S->>Y: Continua o vídeo
```

- **Passar por uma decisão:** é o tempo anterior ficar antes do minuto e o atual ficar nele ou logo depois, com o vídeo tocando. Um avanço maior do que o relógio permite, na velocidade do vídeo e com 1 s de folga, é um salto, e não pausa.
- **Posição salva:** com a pergunta aberta, é o minuto dela, mesmo que o vídeo tenha passado um pouco. Depois de pular, é o segundo seguinte.
- **Tela cheia:** a página pede para sair dela. Se o navegador recusa, o vídeo fica pausado, e tocar segue.
- **Precisão:** o player é consultado algumas vezes por segundo só para isso. Salvar a posição continua a cada 10 s.
- **A divisão não vai no HTML inicial** para quem ainda não respondeu.
- **Texto que mudou:** a resposta leva um resumo da pergunta e das opções. Se o atual é outro, nada é gravado, e a pergunta atual volta.
- **Travas:** responder trava a aula e a decisão, nesta ordem, contra quem as muda. Salvar, remover ou arquivar uma decisão trava as duas na mesma ordem: ou a resposta chega antes, e a decisão não é apagada nem muda de texto, ou ela é recusada.
- **Falha:** se o envio falhar, a pessoa pode pular e seguir a aula.
