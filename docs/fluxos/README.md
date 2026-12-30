# Fluxos da aplicação

| Arquivo | O que mostra |
|---|---|
| [aluno.md](aluno.md) | Entrar, se apresentar, escolher um curso, assistir, perguntar, conversar no espaço geral, investigar o incidente da semana |
| [admin.md](admin.md) | Criar cursos e escolher instrutores (admin); montar, publicar, manter, responder dúvidas e colocar decisões no vídeo (instrutor) |
| [sistema.md](sistema.md) | O que acontece por trás: módulos, dados, tempo real e regras de acesso |
| [ideias.md](ideias.md) | Fluxos já desenhados que estão fora dos marcos: e-mail de segunda-feira e desafio |

**Quem é quem:**

- **Admin:** papel da conta, dado pelo console. Cria cursos, escolhe os instrutores e acessa todos os cursos. Não precisa ser instrutor.
- **Instrutor:** vínculo com um curso, dado pelo admin. Um curso tem um ou mais, e todos sempre têm acesso a ele, sem matrícula.
- **Aluno:** quem se matriculou no curso.

A mesma pessoa pode ser instrutora em um curso e aluna em outro. Não há painel geral de usuários.

**Marcos:** os rótulos `M1`, `M2` e assim por diante são os do [ROADMAP.md](../../ROADMAP.md).

**Cores:** claro é tela, azul é ação do sistema, dourado é resultado, vermelho é erro ou bloqueio.

## Mapa geral

```mermaid
flowchart TD
    V(["Visitante"]) --> CAT["Catálogo de cursos"]
    V --> LOGIN["Entrar ou criar conta"]
    CAT --> CURSO["Página do curso"]
    CURSO -->|"quer assistir"| LOGIN
    LOGIN --> SEMANA
    LOGIN -->|"conta nova"| PRIMEIRO["Primeiro acesso"]
    PRIMEIRO --> SEMANA

    subgraph ALUNO["Área de todos os membros"]
        SEMANA["Início"] --> AULA["Aula"]
        SEMANA --> DISC["Discussão da aula"]
        SEMANA --> INCIDENTE["Incidente da semana"]
        LISTA["Incidentes: os já publicados"] --> INCIDENTE
        SEMANA --> GERAL["Comunidade: espaço geral"]
        AULA --> DISC
        FORUM["Fórum do curso"] --> DISC
    end

    subgraph ADMIN["Área do admin e dos instrutores"]
        GESTAO["Gestão de cursos"] -->|"só admin"| CRIAR["Criar curso e escolher instrutores"]
        CRIAR --> EDITOR["Editor do curso"]
        GESTAO --> EDITOR
        EDITOR --> PUBLICAR["Publicação"]
    end

    SEMANA -->|"se for admin ou instrutor"| GESTAO
    CURSO -->|"se tiver acesso ao curso"| FORUM
    GESTAO --> FORUM
    PUBLICAR -.->|"aparece no"| CAT

    classDef tela fill:#f3f1eb,stroke:#0f1114,color:#0f1114
    classDef pessoa fill:#0f1114,stroke:#c2a060,color:#f3f1eb
    class CAT,LOGIN,PRIMEIRO,CURSO,SEMANA,GERAL,AULA,FORUM,INCIDENTE,LISTA,DISC,GESTAO,CRIAR,EDITOR,PUBLICAR tela
    class V pessoa
```

## O ciclo completo

É o que funciona com todos os marcos até o M5 prontos. Dá para apresentar antes: a partir do M2, a hipótese já aparece no incidente e no Início.

```mermaid
sequenceDiagram
    actor D as Admin
    actor I as Instrutor
    participant P as Plataforma
    actor A as Aluno
    actor B as Outro aluno

    D->>P: Cria o curso e escolhe os instrutores
    P-->>I: Curso aparece na Gestão de cursos
    I->>P: Cria módulos e aulas
    I->>P: Coloca uma decisão no minuto 08:10
    I->>P: Publica
    P-->>A: Curso aparece no catálogo
    A->>P: Começa o curso
    P-->>A: Matrícula criada, abre a primeira aula
    P-->>A: O vídeo pausa em 08:10 com a decisão
    A->>P: Escolhe uma opção
    P-->>A: Mostra como os outros se dividiram
    A->>P: Pergunta no minuto 12:34
    P-->>I: Pergunta aparece no fórum do curso, sem resposta
    B->>P: Responde
    P-->>A: Resposta aparece na hora
    A->>P: Marca como aceita
    A->>P: Conclui a aula
    P-->>A: Progresso atualizado
    P-->>A: O Início mostra o incidente novo
    A->>P: Abre as pistas durante a semana, dá um palpite e explica o que elas mostram
    P-->>A: Na segunda-feira seguinte, a causa real, o que os outros escolheram e por quê
```

## Quem pode fazer o quê

Os papéis valem por curso: em um curso onde não é instrutora nem matriculada, a pessoa conta como "sem matrícula".

| Ação | Visitante ou sem matrícula | Matriculado | Instrutor do curso | Admin |
|---|---|---|---|---|
| Ver catálogo e página do curso | Sim | Sim | Sim | Sim |
| Assistir aula | Não | Sim | Sim | Sim |
| Ver o fórum do curso, perguntar e responder | Não | Sim | Sim | Sim |
| Ver o espaço geral, começar conversa e responder | Só com conta | Sim | Sim | Sim |
| Responder a uma decisão do vídeo | Não | Sim | Só se matriculado; senão, vê a divisão direto | Só se matriculado; senão, vê a divisão direto |
| Investigar o incidente | Só com conta | Sim | Sim | Sim |
| Ver o resultado do incidente | Só depois da semana dele e da própria resposta | Só depois da semana dele e da própria resposta | Só depois da semana dele e da própria resposta | Só depois da semana dele e da própria resposta |
| Ler o quadro de evidências de um incidente | Só com conta, depois da própria resposta | Só depois da própria resposta | Só depois da própria resposta | Só depois da própria resposta |
| Publicar uma evidência | Só com conta, depois do palpite e até domingo | Só depois do palpite e até domingo | Só depois do palpite e até domingo | Só depois do palpite e até domingo |
| Editar a própria evidência, até domingo, ou apagá-la, sempre | Só com conta | Só a que escreveu | Só a que escreveu | Só a que escreveu |
| Aceitar resposta | Só na própria conversa do espaço geral | Só na própria pergunta | Só na própria pergunta | Só na própria pergunta |
| Editar ou apagar uma conversa, pergunta ou resposta | Só o que escreveu no espaço geral | Só o que escreveu | Só o que escreveu | Só o que escreveu |
| Ver o curso em rascunho | Não | Não | Sim | Sim |
| Editar, publicar e arquivar o curso | Não | Não | Sim | Sim |
| Criar, editar e arquivar decisões no vídeo | Não | Não | Sim | Sim |
| Criar curso e apagar rascunho | Não | Não | Não | Sim |
| Escolher e trocar os instrutores | Não | Não | Não | Sim |

## Decisões que os fluxos exigiram

O roadmap não cobria estes casos. Usei a opção mais simples em cada um; mude o que não fizer sentido.

| Caso | Adotado nos diagramas |
|---|---|
| Visitante sem conta | Vê o catálogo e o curso, mas precisa entrar para assistir |
| Curso arquivado com alunos | Sai do catálogo; quem já está matriculado continua, inclusive no fórum |
| Curso arquivado | Pode ser publicado de novo, com os mesmos alunos; nunca volta para rascunho |
| Rascunho apagado | Só pelo admin e sem alunos; as perguntas feitas nele deixam de aparecer |
| Curso concluído | A pessoa continua com acesso às aulas e ao fórum |
| Instrutor ou admin abre uma aula sem matrícula | Vê tudo, mas a visita não conta como progresso |
| Curso com vários instrutores | Todos têm as mesmas permissões |
| Escolher um instrutor | A pessoa precisa já ter conta |
| Curso sem instrutor | Não existe: é preciso um para criar, e o último não pode ser retirado |
| Instrutor retirado do curso | Perde o acesso, a não ser que esteja matriculado; as respostas dele ficam, sem o selo |
| Curso publicado que já tem alunos | Não volta para rascunho, só pode ser arquivado |
| Aula de texto | Concluída por botão |
| Aula de vídeo | Concluída quando o vídeo termina ou por botão |
| Vídeo que deixou de permitir incorporação | Mostra link para o YouTube e mantém o botão de concluir |
| Aula nova em curso já concluído | A conclusão do curso continua valendo |
| Aula removida ou arquivada que era a única pendente de um aluno | O curso dele passa a concluído |
| Aula movida para outro lugar do curso | O progresso e as perguntas vão com ela; a próxima aula segue a ordem nova |
| Aula arquivada que volta ao curso | Entra no fim do módulo; reabre o curso de quem o concluiu sem ela, enquanto ela estava fora |
| Módulo com alguma aula já começada | As aulas são arquivadas, e ele fica no editor, invisível para os alunos |
| Endereço de uma aula arquivada | Diz que ela saiu do curso, com o link para a página dele |
| Aula removida ou arquivada com a página dela aberta | A página fica, com o que a pessoa escreve; concluir ou perguntar diz que a aula saiu do curso |
| Pergunta de uma aula removida ou arquivada | Continua no fórum do curso, com "Aula removida" no lugar do título |
| Trocar o vídeo de uma aula já começada | Pede confirmação; a posição de todos volta ao início, e o que foi concluído continua |
| Página aberta com o vídeo antigo | Continua tocando, sem salvar a posição, com o aviso de que o vídeo mudou |
| Pergunta com minuto de um vídeo que a aula não tem mais | O minuto aparece com "do vídeo anterior", sem link |
| Trocar o vídeo de uma aula com decisões | Pede confirmação, mesmo que ninguém a tenha começado. Elas deixam de aparecer, porque os minutos mudam; voltam se o vídeo antigo voltar |
| Decisão com respostas | Só o minuto pode mudar; pergunta e opções ficam travadas |
| Semana sem incidente novo | O Início mostra o mais recente em que a pessoa não respondeu |
| Palpite enviado no domingo e recebido na segunda-feira | Não é gravado: vale o que já havia ou, sem nenhum, o diagnóstico passa a ser definitivo |
| Evidência enviada no domingo e recebida na segunda-feira | Não é gravada, e a frase continua na tela |
| Incidente com data futura | Página não encontrada, também para admin |
| Curso relacionado que não está publicado | O link não aparece no incidente |
| Primeiro acesso adiado ou incompleto | Nada fica bloqueado; o Início mostra um aviso, que a pessoa pode dispensar |
| Fórum do curso ainda vazio | A página do curso mostra só o link para abri-lo, e o catálogo não mostra aviso |
| Pessoa sem apresentação | Aparece só com o nome |
| Conta que não existe mais | O que ela escreveu continua, com "Conta removida" |
| Apagar uma conversa que outras pessoas responderam | As respostas são apagadas junto |
| Dúvida de aula publicada no espaço geral | Fica onde está; não há como mover na POC |
| Conversa inadequada no espaço geral | O responsável pelo app remove pelo console, como no resto da plataforma |
