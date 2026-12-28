# Fluxos guardados

[Voltar ao mapa geral](README.md)

Ideias já desenhadas que **não estão em nenhum marco**. Só entram se passarem para um marco no [ROADMAP.md](../../ROADMAP.md#ideias-para-avaliar). Nesse caso, o conteúdo daqui volta para [aluno.md](aluno.md) e [sistema.md](sistema.md).

## 1. E-mail de segunda-feira

Depende do deploy, de um serviço de envio e da confirmação do endereço no cadastro.

Alcança quem não abriu a plataforma. Leva uma ação só: investigar o incidente novo.

```mermaid
flowchart TD
    A(["Segunda-feira, 9h"]) --> B{"Saiu um incidente nesta semana?"}
    B -->|"não"| X(["Não envia"])
    B -->|"sim"| C{"A pessoa pediu para não receber?"}
    C -->|"sim"| X
    C -->|"não"| D{"Já concluiu o incidente?"}
    D -->|"sim"| X
    D -->|"não"| E["E-mail: título e situação"]
    E --> F{"Onde clica?"}
    F -->|"investigar"| G(["Incidente, depois do login se precisar"])
    F -->|"parar de receber"| H["Página de confirmação"] --> I(["Não recebe mais"])

    classDef tela fill:#f3f1eb,stroke:#0f1114,color:#0f1114
    classDef sistema fill:#2747d6,stroke:#2747d6,color:#f3f1eb
    classDef fim fill:#c2a060,stroke:#0f1114,color:#0f1114
    class H tela
    class E sistema
    class A,G,I,X fim
```

- **Conteúdo:** só o título e a situação. Pistas, causas possíveis e explicação ficam na plataforma.
- **Quantidade:** no máximo um por incidente, sem lembrete depois.
- **Tom:** direto, sem cobrar ausência: "Incidente da semana: o checkout ficou lento às 14h".
- **Parar de receber:** não exige login e pede um clique de confirmação, porque alguns programas de e-mail abrem os links sozinhos. A mesma página permite voltar a receber.

### Bastidores

```mermaid
sequenceDiagram
    participant T as Job de segunda-feira
    participant P as Practice
    participant I as Identity
    participant DB as PostgreSQL
    actor A as Pessoa

    T->>P: Saiu um incidente nesta semana?
    opt Saiu
        loop Cada lote de membros
            P->>I: member_ids
            I-->>P: IDs
            P->>DB: Retira quem recusou ou já concluiu
            P->>T: Enfileira um job por pessoa
        end
    end

    loop Um job por pessoa
        P->>DB: Confere de novo se recusou ou concluiu
        P->>I: email_addresses
        I-->>P: Endereço
        P->>DB: Registra o aviso
        alt Já havia registro
            DB-->>P: Índice único impede o segundo envio
        else Primeiro aviso deste incidente
            P-)A: E-mail com título e situação
        end
    end
```

- **Horário:** 9h em `America/Sao_Paulo`. A publicação do incidente não depende deste job.
- **Registro antes do envio:** se o envio falhar de vez, a pessoa fica sem aquele aviso. É melhor do que receber dois.
- **Falha isolada:** um endereço com problema não impede os outros, porque cada pessoa tem o seu job.
- **Parar de receber:** o link leva um código assinado, que identifica a pessoa sem login e só serve para isso.
- **Na máquina local:** o e-mail é gerado e conferido, mas não sai para ninguém. O envio real depende do deploy.

### API e dados

| Módulo | Chamada | Para quê |
|---|---|---|
| `Identity` | `member_ids(after:, limit:)` | Todos os membros, em lotes, para o e-mail de segunda-feira |
| `Identity` | `email_addresses(ids)` | Endereços para o mesmo e-mail, em lote. Separada de `profiles`, para o e-mail não chegar às telas por engano |

```mermaid
erDiagram
    practice_incident_notices {
        bigint id PK
        bigint incident_id FK
        bigint user_id
    }
    practice_notice_opt_outs {
        bigint id PK
        bigint user_id
    }

    practice_incidents ||--o{ practice_incident_notices : avisa
    identity_users ||..o{ practice_incident_notices : recebe
    identity_users ||..o| practice_notice_opt_outs : recusa
```

| Tabela | Índice único |
|---|---|
| `practice_incident_notices` | `incident_id`, `user_id` |
| `practice_notice_opt_outs` | `user_id` |

## 2. Desafio

Um problema com uma restrição: "implemente uma fila sem Redis". Comparar soluções é a recompensa, então primeiro a pessoa envia a sua.

```mermaid
flowchart TD
    A(["Abre o desafio"]) --> B{"Está logado?"}
    B -->|"não"| C["Login ou cadastro"] --> A
    B -->|"sim"| N{"Já foi publicado?"}
    N -->|"não"| O(["Página não encontrada"])
    N -->|"sim"| D{"Já enviou a sua solução?"}
    D -->|"não"| E["Problema, restrição e quantas soluções existem"]
    E --> F["Escreve a explicação e, se quiser, o código"]
    F -->|"salva rascunho"| G(["Retoma depois"])
    F -->|"envia"| H{"Tem explicação?"}
    H -->|"não"| I["Mostra o erro"] --> F
    H -->|"sim"| P{"Confirma? Não dá para editar depois"}
    P -->|"não"| F
    P -->|"sim"| J["Grava o envio"]
    J --> K
    D -->|"sim"| K["Soluções dos outros"]
    K --> L(["Abre uma, ao lado da sua"])

    classDef tela fill:#f3f1eb,stroke:#0f1114,color:#0f1114
    classDef sistema fill:#2747d6,stroke:#2747d6,color:#f3f1eb
    classDef fim fill:#c2a060,stroke:#0f1114,color:#0f1114
    classDef erro fill:#b80f14,stroke:#b80f14,color:#f3f1eb
    class C,E,F,K tela
    class J sistema
    class G,L fim
    class I,O erro
```

- **Quem participa:** todo membro com conta, sem matrícula em curso nenhum.
- **Prazo:** não há. O desafio continua aberto depois que sai um novo.
- **Antes de enviar:** a pessoa vê só a quantidade de soluções. Abrir o endereço de uma solução leva de volta ao desafio.
- **Vale para todos:** instrutores e admin também precisam enviar a sua.
- **Rascunho:** só o autor vê, e ele não libera as soluções dos outros.
- **Código:** é mostrado como texto e nunca é executado pela plataforma.
- **Ordem:** das mais recentes para as mais antigas, com o nome de quem enviou. Não há votos nem comentários.
- **Primeira pessoa a enviar:** vê o aviso de que as próximas soluções aparecerão ali.

### Bastidores

```mermaid
sequenceDiagram
    actor A as Pessoa
    participant P as Practice
    participant DB as PostgreSQL
    participant I as Identity

    A->>P: Abre o desafio
    P->>DB: Busca o desafio e a solução da pessoa
    alt Ainda não enviou
        P-->>A: Problema, restrição, rascunho e quantas soluções existem
        A->>P: Envia a solução
        P->>P: Confere se há explicação
        P->>DB: Preenche submitted_at, se estiver vazio
    end
    P->>DB: Soluções enviadas pelos outros
    P->>I: profiles, em lote
    I-->>P: Nomes
    P-->>A: Soluções dos outros
```

- **Quem pode ver:** a regra fica no model (`challenge.solutions_visible_to?(user_id)`) e vale para a lista e para o endereço de cada solução.
- **Rascunho:** é a mesma linha em `practice_solutions`, com `submitted_at` vazio. Não entra em lista nem em contagem.
- **Depois do envio:** o model recusa qualquer mudança na explicação e no código.
- **Código dos outros:** é texto de terceiros, então sempre sai escapado no HTML.

### API e dados

| Módulo | Chamada | Para quê |
|---|---|---|
| `Practice` | `pending_challenge(user_id)` | Sua semana: desafio mais recente que ela não enviou. Nulo se não houver |

```mermaid
erDiagram
    practice_challenges {
        bigint id PK
        string title
        text problem
        string restriction "sem Redis"
        date published_on
        bigint course_id "opcional"
    }
    practice_solutions {
        bigint id PK
        bigint challenge_id FK
        bigint user_id
        text explanation
        text code "opcional"
        datetime submitted_at "vazio no rascunho"
    }

    practice_challenges ||--o{ practice_solutions : recebe
    identity_users ||..o{ practice_solutions : resolve
    learning_courses |o..o{ practice_challenges : relaciona
```

| Tabela | Índice único |
|---|---|
| `practice_solutions` | `challenge_id`, `user_id` |

O desafio mais recente que a pessoa ainda não enviou apareceria em Sua semana.
