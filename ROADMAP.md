# Roadmap: POC de plataforma de comunidade

Documento vivo. A ordem dos marcos é a ordem de prioridade: a partir do M2, dá para parar no fim de qualquer um deles, ir direto para o M6 e mostrar a hipótese funcionando.

## Objetivo

1. Aprender Rails, Hotwire (Turbo e Stimulus) e PostgreSQL construindo algo real.
2. Mostrar raciocínio de produto, não só código.

**Hipótese de produto:** um dev sênior tem pouco tempo e muita coisa disputando a atenção dele. Ele volta toda semana se a plataforma o chamar por algo que valha a pena e caiba no tempo que tem. Por isso, ela responde "o que vale a minha atenção agora?" em vez de mostrar um feed infinito.

**Stack:** Ruby 4.0, Rails 8.1, Hotwire, PostgreSQL. Versões controladas pelo [Mise](https://mise.jdx.dev). Vídeos públicos do YouTube, incorporados com crédito ao canal.

**Visual:** seguir o [DESIGN.md](DESIGN.md) (cores, fontes e formas).

**Fluxos:** diagramas do aluno, do admin e do instrutor, e do sistema em [docs/fluxos](docs/fluxos/README.md).

## Arquitetura: monólito modular

Uma aplicação, um deploy e um banco, com o código dividido em módulos de fronteira clara. A referência é o whitepaper [Arquiteturas Modulares](https://github.com/tech-leads-club/modular-architectures-principles).

**Escolha consciente:** o próprio whitepaper (seção 7.3) sugere um monólito simples para times de 1 a 3 pessoas e protótipos. Aqui o padrão é adotado para aprender e para mostrar como a base cresceria. Por isso, só entra o que cabe em uma POC.

### Módulos

Cada módulo só depende dos que estão acima dele na tabela.

| Módulo | Responsabilidade | Pode depender de | Nasce em |
|---|---|---|---|
| `Platform` | Classes base do Rails, componentes visuais e Markdown, sem regra de negócio | - | M0 |
| `Identity` | Conta, sessão, papel (membro ou admin), apresentação e interesses da pessoa | `Platform` | M0 |
| `Learning` | Cursos, instrutores de cada curso, aulas, decisões no vídeo, criação de conteúdo, matrícula, progresso | `Platform`, `Identity` | M1 |
| `Community` | Perguntas, respostas, espaço geral, fórum de cada curso | `Platform`, `Identity`, `Learning` | M3 |
| `Practice` | Incidente da semana | `Platform`, `Identity`, `Learning` | M2 |

**Por que existe o `Platform`:** a aplicação principal depende dos módulos, e o Packwerk não aceita dependência em ciclo. Se `ApplicationRecord` e `ApplicationController` ficassem em `app/`, todo módulo dependeria da aplicação e o ciclo se fecharia.

A gestão de cursos fica dentro de `Learning`, porque usa os mesmos dados da aula. A página inicial, "Início", fica na aplicação principal, porque junta dados de vários módulos. Ela não tem regra de negócio: escolher as discussões relevantes, por exemplo, é papel de `Community`.

A API pública de cada módulo está em [docs/fluxos/sistema.md](docs/fluxos/sistema.md#2-api-pública-e-eventos).

### Estrutura de pastas

```
community-poc/
├── mise.toml                        # versão do Ruby
├── package.yml                      # raiz: depende de todos os packs
├── packwerk.yml
├── app/                             # composição, sem regra de negócio
│   ├── controllers/
│   │   ├── contributions_controller.rb # um dia do mapa do Início
│   │   └── weeks_controller.rb      # Início
│   ├── channels/application_cable/
│   └── views/
│       ├── layouts/
│       ├── weeks/
│       └── slots/                   # espaços que Community preenche nas
│                                    # telas de Learning: _lesson_discussion,
│                                    # _course_forum, _forum_waiting,
│                                    # _forum_unanswered_count
├── config/routes.rb                 # draw(:identity), draw(:learning)...
├── db/
│   ├── migrate/                     # um banco, tabelas com prefixo
│   └── seeds.rb                     # chama o seed de cada módulo
├── public/fonts/                    # Geist e Geist Mono, usadas pelo app e
│                                    # pelas páginas de erro
└── packs/
    ├── platform/
    │   ├── package.yml
    │   ├── app/
    │   │   ├── controllers/application_controller.rb
    │   │   ├── models/              # application_record, markdown,
    │   │   │                        # long_date (o dia por extenso),
    │   │   │                        # heat_map (dias, meses e tons do mapa)
    │   │   ├── jobs/application_job.rb
    │   │   └── views/ui/            # botão, etiqueta, barra de progresso,
    │   │                            # segmentos, divisão das escolhas
    │   └── test/
    ├── identity/
    │   ├── package.yml
    │   ├── app/
    │   │   ├── public/
    │   │   │   ├── identity.rb      # API pública
    │   │   │   └── identity/        # authentication, profile, preferences,
    │   │   │                        # topic
    │   │   ├── models/identity/     # user, session, interest, onboarding
    │   │   ├── controllers/identity/
    │   │   ├── views/identity/
    │   │   └── javascript/          # cartão do primeiro acesso, aviso de
    │   │                            # sessão encerrada
    │   ├── config/
    │   │   ├── routes/identity.rb
    │   │   └── locales/             # nomes dos campos em português
    │   ├── db/seeds.rb              # contas fictícias: instrutores e membros
    │   ├── lib/tasks/               # comandos de terminal: redefinir senha
    │   └── test/
    ├── learning/
    │   ├── package.yml
    │   ├── app/
    │   │   ├── public/
    │   │   │   ├── learning.rb      # API pública
    │   │   │   └── learning/        # objetos só de leitura
    │   │   ├── models/learning/     # course, course_instructor, section,
    │   │   │                        # lesson, enrollment, lesson_progress,
    │   │   │                        # submitted_once (reenvio sem duplicar),
    │   │   │                        # typed_text (limpa o que foi digitado),
    │   │   │                        # decision_point, decision_option,
    │   │   │                        # decision_answer, activity_log (o que
    │   │   │                        # conta no mapa do Início), showcase (o
    │   │   │                        # destaque e os cartões de Cursos)
    │   │   ├── controllers/learning/
    │   │   │   └── manage/          # área do admin e dos instrutores
    │   │   ├── views/learning/      # em covers/, a capa de cada assunto
    │   │   └── javascript/          # player, tamanho do vídeo, escolha em
    │   │                            # uma decisão, prévia do vídeo, escolha de
    │   │                            # instrutores, telas em que se escreve,
    │   │                            # reordenação, minutos
    │   ├── config/
    │   │   ├── routes/learning.rb
    │   │   └── locales/
    │   ├── db/seeds.rb              # cursos de demonstração
    │   └── test/
    ├── community/                   # mesma forma: question, answer, written
    │                                # (o que as duas têm em comum),
    │                                # question_list (filtros e páginas),
    │                                # weekly_picks (as do Início),
    │                                # activity_log (o que conta no mapa),
    │                                # no_access. Em javascript/, a conversa
    │                                # aberta, a discussão da aula e o botão que
    │                                # pergunta sobre um minuto, o minuto da
    │                                # pergunta e os blocos do fórum
    └── practice/                    # mesma forma: incident, clue, cause,
                                     # investigation, clue_opening, activity_log
```

O nome do módulo se repete dentro das pastas (`models/learning/lesson.rb`) porque é assim que o Rails encontra `Learning::Lesson`.

Exemplo de `packs/learning/package.yml`:

```yaml
enforce_dependencies: true
enforce_privacy: true      # a partir do M1, com packwerk-extensions
dependencies:
  - packs/platform
  - packs/identity
```

### Regras

1. **Fronteira:** um módulo só usa o que está no `app/public` de outro. Nunca um model alheio. O `Platform` é a exceção: tudo nele é público, e por isso nada de negócio entra ali.
2. **Dados:** cada módulo tem suas tabelas, com prefixo (`learning_lessons`). Entre módulos, guarda-se só o ID, sem associação do Active Record.
3. **Leitura:** chamada direta à API pública, em lote quando for lista (`Identity.profiles(ids)`), para evitar N+1. A API recebe IDs e devolve objetos simples (`Data.define`), nunca um model.
4. **Reação:** quando um módulo precisar reagir a outro que não o conhece, use eventos com `ActiveSupport::Notifications`. São publicados depois do commit, levam só IDs e, quando a data importa, o momento da ação, e quem ouve apenas enfileira um job. Hoje nenhum fluxo precisa disso.
5. **Tela:** a discussão da aula, as conversas do fórum na página do curso, o aviso de quem espera ajuda no catálogo e a contagem na Gestão de cursos entram nas telas de `Learning` por Turbo Frames servidos por `Community`. Os frames ficam em `app/views/slots/`, na aplicação, para `Learning` não apontar para uma rota de `Community`. Se `Community` ou `Practice` falhar, o vídeo e a gestão de cursos continuam funcionando.
6. **Navegador:** módulos conversam por eventos do DOM. Ao clicar em `12:34` na aula, `Community` dispara `video:seek` e o player de `Learning` escuta.

### Ferramentas

- **`packs-rails`:** faz o Rails carregar o código em `packs/`.
- **`packwerk`:** `check` acusa dependência não declarada e `validate` acusa ciclos. Os dois rodam no CI desde o M0.
- **`packwerk-extensions`:** acusa uso de código privado de outro módulo. Entra no M1, quando `Learning` passa a usar `Identity`.

Limite conhecido: o Packwerk só analisa referências a constantes. Ele não vê rotas, partials nem uma consulta SQL na tabela de outro módulo. Isso depende de revisão.

Dois cuidados de configuração:

- `bin/rails test` sozinho só roda a pasta `test/`. Os testes ficam em `packs/*/test`, e o CI precisa incluí-los.
- O JavaScript que fica dentro de um pack precisa ser registrado no importmap.

### O que fica de fora, por enquanto

- Deploy e escala independentes por módulo: há um só app.
- Outbox: só faria falta com eventos entre módulos, e hoje não há nenhum.

## LMS: o que "completo" significa aqui

Um LMS não tem fim natural, então o limite é este: **um admin cria o curso e escolhe os instrutores, um instrutor monta e publica, e um membro faz esse curso até o fim.** O que não é necessário para esse ciclo fica para depois.

| Parte | Agora (M1 e M4) | Se sobrar tempo | Fora |
|---|---|---|---|
| Estrutura | Curso, módulo, aula e ordem | Trilhas com vários cursos | Pré-requisitos entre aulas |
| Conteúdo | Vídeo do YouTube e texto | Arquivos para baixar | Upload de vídeo, SCORM |
| Publicação | Rascunho, publicado, arquivado | Prévia como aluno | Agendamento, versões |
| Aluno | Matrícula, progresso, conclusão | Certificado | Turmas, notas |
| Avaliação | - | Quiz simples por módulo | Provas, correção manual |
| Gestão | Admin cria cursos e escolhe os instrutores; instrutor edita os seus | Relatório do instrutor | Permissões diferentes entre instrutores do mesmo curso |

**Nomes no código:** `Course` > `Section` > `Lesson`. Na tela, `Section` aparece como "Módulo". Não dá para usar `Module` com segurança, porque já é uma classe do Ruby, e "módulo" neste documento também é a divisão da arquitetura.

## Visão geral

| Marco | Entrega | Prioridade | Esforço | O que ensina da stack |
|---|---|---|---|---|
| M0 | Base no ar, na máquina local | Essencial | M | Projeto Rails, módulos, autenticação, testes |
| M1 | Aula com progresso | Essencial | M | Models, migrations, controllers, views, Stimulus |
| M2 | Incidente, Início e primeiro acesso | Essencial | G | Consultas e agregações no PostgreSQL, índices parciais, conteúdo sob demanda com Turbo, composição de telas |
| M3 | Comunidade: espaço geral e discussão na aula | Essencial | G | Turbo Frames, Turbo Streams em tempo real, API entre módulos |
| M4 | Gestão de cursos | Essencial | G | Formulários, validações, autorização, reordenação com Stimulus |
| M5 | Decisão no vídeo | Essencial | M | Stimulus controlando o player, regras de quem pode ver o quê |
| Início | Retomar e contribuições | Essencial | M | Consultas por dia no fuso da pessoa, falha isolada por módulo, teclado e popover com Stimulus |
| Página da aula | Assistir, perguntar e responder sem perder o vídeo | Essencial | M | Um só player que muda de tamanho, eventos no navegador entre módulos, estado que sobrevive à troca de um Turbo Frame |
| Incidente em grupo | Uma pista por dia, e a causa real para todos na segunda-feira seguinte | Essencial | G | Regras que dependem da data sem job, o que cada pessoa pode ver em cada momento, contagens de antes e depois |
| M6 | Deploy e apresentação | Essencial | M | Deploy e configuração de produção |

Esforço: P (pequeno), M (médio), G (grande). O M6 acontece sempre. Se o tempo apertar, o corte vem do fim: primeiro o M5, depois o M4.

## Marcos

### M0. Base no ar

- [x] Ruby 4.0 fixado no `mise.toml`, Rails instalado, PostgreSQL no Docker
- [x] Projeto Rails criado, com Git
- [x] `packs-rails` e `packwerk` funcionando com Ruby 4.0 e Rails 8.1
- [x] Pack `platform` com as classes base e os componentes visuais
- [x] Módulo `Identity` com cadastro, login e logout
- [x] Testes unitários, `packwerk check` e `packwerk validate` rodando no CI
- [x] Tokens e fontes do `DESIGN.md` aplicados no layout base

**Pronto quando:** uma pessoa consegue criar conta e entrar no app rodando na máquina local, e o CI falha se um módulo usar outro sem declarar.

### M1. Aula com progresso

- [x] Módulo `Learning`: `Course` > `Section` > `Lesson` (com `external_video_id`)
- [x] Verificação de código privado ligada no CI
- [x] Curso com um ou mais instrutores, mostrados na página do curso
- [x] Matrícula criada ao começar um curso
- [x] Seed com 2 cursos e 6 a 8 vídeos que permitam incorporação
- [x] Páginas de catálogo, curso e aula
- [x] Player que salva a posição e retoma de onde parou
- [x] Aula concluída atualiza a barra de progresso sem recarregar a página

**Pronto quando:** entro, assisto um pouco, saio, volto e o vídeo continua do mesmo ponto.

### M2. Incidente, Início e primeiro acesso

**Incidente da semana**

- [x] Módulo `Practice`
- [x] Um caso de produção novo toda segunda-feira, aberto a todos os membros
- [x] Pistas (log, métrica, `EXPLAIN`, código) que a pessoa abre na ordem que quiser
- [x] Um diagnóstico por pessoa, escolhido entre 4 a 6 causas possíveis, sem poder trocar
- [x] Depois do diagnóstico: a causa real, a explicação, o que os outros escolheram e que pistas abriram
- [x] Sair no meio e retomar com as pistas já abertas
- [x] Incidentes anteriores continuam disponíveis
- [x] Seed com 3 incidentes e investigações de exemplo. As datas são relativas ao dia em que o seed roda: o mais novo sai na segunda-feira daquela semana, e os outros nas duas anteriores

**Início**

- [x] Continuar de onde parei
- [x] Incidente da semana, com o estado da pessoa: não começou, investigando ou concluído

**Primeiro acesso**

- [x] Depois do cadastro, três etapas opcionais: o que a pessoa faz e em que trabalha agora, o que quer aprender e em que pode ajudar, e quanto tempo tem por semana
- [x] "Preencher depois" em qualquer etapa, sem perder o que já foi escrito. O Início lembra quem não terminou, até a pessoa completar ou dispensar o aviso
- [x] A pessoa edita as respostas quando quiser, pelo próprio nome no menu
- [x] As respostas mudam o Início: curso sugerido pelo assunto, e o incidente em primeiro lugar para quem tem menos de 1 hora

**Pronto quando:** em uma tela, sem rolar, sei o que fazer esta semana. Investigo o incidente em até 10 minutos, dou o diagnóstico e vejo como os outros chegaram ao deles. Antes do diagnóstico, a causa real não aparece nem no HTML da página. Um incidente com data futura não abre. Quem adia todas as etapas do primeiro acesso usa a plataforma sem bloqueio. Remover o módulo `Practice` não exige mudar `Learning`.

### M3. Comunidade: espaço geral e discussão na aula

**Na aula e no curso**

- [x] Módulo `Community`, com a discussão carregada na aula por Turbo Frame
- [x] Perguntas e respostas
- [x] Pergunta ancorada no minuto do vídeo: clicar em `12:34` leva o player até lá
- [x] Respostas aparecem em tempo real para quem está na página
- [x] Quem perguntou marca a resposta aceita
- [x] Fórum do curso, que reúne as perguntas das suas aulas, com filtro "sem resposta"
- [x] Só matriculados, instrutores do curso e admin acessam a discussão e o fórum
- [x] A página do curso mostra duas conversas do fórum, com o link para abri-lo
- [x] O catálogo mostra, em cada curso da pessoa, quantas pessoas esperam ajuda no fórum

**Espaço geral**

- [x] Página Comunidade, no menu, aberta a todos os membros, sem matrícula
- [x] Conversa sem aula nem minuto, com um assunto obrigatório de uma lista fixa
- [x] Filtros por assunto e "sem resposta". As de atividade mais recente vêm primeiro, em páginas, sem rolagem infinita
- [x] Respostas em tempo real e resposta aceita funcionam como na aula
- [x] Quem escreveu edita ou apaga a própria conversa e a própria resposta
- [x] Quem escreve aparece com o que faz, se tiver contado no primeiro acesso
- [x] Seed com 12 conversas em todos os assuntos, para o espaço não nascer vazio

**Início**

- [x] Até três conversas dos cursos da pessoa e do espaço geral, com o motivo de cada uma ("é da aula que você está fazendo", "você disse que pode ajudar com isso")

**Pronto quando:** duas pessoas em navegadores diferentes conversam sobre um trecho da aula sem recarregar a página. Uma conta nova, sem curso nenhum, começa uma conversa no espaço geral e recebe resposta. Se a discussão falhar, a aula continua funcionando.

### M4. Gestão de cursos

- [x] Papel de admin em `Identity`: cria cursos, escolhe os instrutores e acessa todos os cursos
- [x] Criar curso exige pelo menos um instrutor; o admin pode trocar a equipe depois
- [x] Cada instrutor acessa e edita só os cursos em que foi colocado
- [x] Editar (título, descrição e assunto) e arquivar curso, publicar de novo e apagar um rascunho
- [x] Criar, editar, remover e reordenar módulos e aulas na mesma tela
- [x] Aula de vídeo: colar o link do YouTube e ver a prévia
- [x] Aula de texto
- [x] Rascunho e publicação; não dá para publicar um curso sem aulas
- [x] Aula que já tem progresso de alunos é arquivada, não apagada, e pode ser restaurada
- [x] A Gestão de cursos mostra quantas perguntas de cada curso estão sem resposta

**Pronto quando:** crio um curso com 2 módulos e 4 aulas pela tela, publico, e outra conta consegue fazer esse curso até o fim.

### M5. Decisão no vídeo

- [x] O instrutor marca um minuto da aula de vídeo e escreve uma pergunta com 2 a 4 opções
- [x] O vídeo pausa nesse minuto; a pessoa escolhe ou pula
- [x] Depois de escolher, ela vê como os outros se dividiram e o vídeo continua
- [x] As decisões da aula ficam listadas abaixo do vídeo
- [x] Decisão que já tem respostas é arquivada, não apagada

**Pronto quando:** crio uma decisão pela tela, e o vídeo pausa no minuto certo para outra conta, que pode pular e seguir assistindo.

### Início: retomar e contribuições

Entra entre o M5 e o M6. "Sua semana" passa a se chamar "Início".

- [x] A pessoa é recebida pelo nome e continua a aula ou o incidente com um clique, sabendo em que ponto está
- [x] Um mapa com os dias dos últimos 12 meses em que ela concluiu aulas e respondeu a decisões; ao clicar em um, o que fez nele
- [x] Conversas e incidentes no mapa
- [x] O mapa funciona no celular e pelo teclado

**Pronto quando:** abro o Início, continuo de onde parei com um clique e, em um dia do mapa, leio o que fiz e volto a cada item. Se `Community` ou `Practice` falhar, a página abre e diz que falta uma parte.

### Página da aula: assistir, perguntar e responder

Entra entre o M5 e o M6.

- [x] As perguntas vêm antes do formulário, que só abre para quem vai perguntar
- [x] No computador, o vídeo fica pequeno ao lado de quem lê e responde
- [x] Perguntar a partir do vídeo, com o minuto marcado, e voltar à pergunta depois de ver um trecho
- [x] Esconder a lista de aulas para aumentar o vídeo
- [x] Os textos da discussão seguem as medidas do `DESIGN.md`

**Pronto quando:** leio, pergunto e respondo com o vídeo à vista no computador e, no celular, volto à pergunta com um toque. Se `Community` falhar, o vídeo, o progresso e a conclusão continuam.

### Incidente em grupo: uma pista por dia e solução em conjunto

Entra entre a página da aula e o M6. O plano está aprovado. Até ele ser construído, os fluxos em `docs/fluxos` descrevem o incidente como ele é hoje, e mudam junto com o código.

Hoje todas as pistas saem de uma vez, e cada pessoa vê a causa real logo depois do próprio diagnóstico. Com uma pista por dia, todos têm a mesma informação ao mesmo tempo, e os membros podem se ajudar durante a semana.

**1. Pistas por dia**

- [ ] Uma pista por dia, de segunda a sexta, no mesmo dia para todos. Quem chega depois encontra todas as que já saíram
- [ ] A pista que ainda não saiu mostra só o dia em que sai, sem o título, que já é uma dica
- [ ] Pistas do seed reordenadas, para a resposta não sair cedo demais

**2. Palpite e causa real na segunda-feira**

- [ ] Durante a semana, o diagnóstico é um palpite, que a pessoa pode trocar até domingo
- [ ] Na segunda-feira seguinte, os palpites travam, e quem participou vê a causa real, a explicação e quantas pessoas mudaram de palpite
- [ ] O Início avisa quem participou que a causa saiu
- [ ] Quem não deu palpite a tempo investiga o caso como hoje: todas as pistas, um diagnóstico definitivo e a resposta na hora

**3. Quadro de evidências**

- [ ] A pessoa liga uma pista a uma causa, "aponta para" ou "descarta", e explica em uma frase
- [ ] O quadro só abre depois do primeiro palpite, para cada um pensar antes de ler os outros

**A confirmar no planejamento**

- Nomes de quem escreveu nas evidências. Os palpites continuam anônimos
- O quadro em `Practice`, com tabela própria e sem depender de `Community`
- O que o quadro mostra depois que a causa sai, e para quem chega a um caso antigo
- Como o visitante da demonstração do M6 vê o ciclo completo, se o caso da semana ainda não tem resposta

**Cuidados:** uma pista por dia não vira obrigação diária, sem cobrança por dia perdido. As entregas 1 e 2 vão juntas para a `main`: só com a primeira, quem diagnosticar cedo ainda veria a causa na hora.

**Pronto quando:** na quarta-feira, vejo três pistas e, das outras, só o dia em que saem. Dou um palpite, leio as evidências dos outros e mudo de ideia. Até domingo, a causa real não aparece para ninguém, nem no HTML da página. Na segunda-feira, o Início me leva a ela.

### M6. Deploy e apresentação

- [ ] Hospedagem escolhida e app publicado; só sai da `main` com o CI verde
- [ ] Dados de demonstração e uma conta pronta para visitantes, com o incidente da semana ainda por investigar
- [ ] README de uma página: problema, hipótese, escolhas, diagrama dos módulos e o que ficou de fora
- [ ] Vídeo de até 3 minutos

**Pronto quando:** alguém que nunca viu o projeto entende a proposta em 3 minutos.

## Ideias para avaliar

Nada aqui está comprometido. Uma ideia só entra em um marco se outra sair ou se os marcos essenciais estiverem prontos.

| Ideia | Valor | Esforço | Opinião inicial |
|---|---|---|---|
| E-mail de segunda-feira com o incidente da semana | Alto | M | Chama quem não abre a plataforma, e ensina jobs recorrentes e e-mail. Só alcança alguém depois do deploy e com o endereço confirmado no cadastro. [Fluxo já desenhado](docs/fluxos/ideias.md#1-e-mail-de-segunda-feira) |
| Desafio com restrição ("implemente uma fila sem Redis") | Médio | M | Repete a mecânica do incidente, pede bem mais tempo e fica vazio com pouca gente. [Fluxo já desenhado](docs/fluxos/ideias.md#2-desafio) |
| Relatório do instrutor: onde param de assistir e onde há mais dúvidas | Alto | M | Junta dados do M1 e do M3; ajuda quem ensina a melhorar a aula |
| Busca em aulas e discussões | Alto | P | O PostgreSQL já faz busca textual |
| Próxima live no Início | Baixo | P | Os dados viriam só do seed, sem tela para criar lives |
| Anotações pessoais com o minuto do vídeo | Médio | P | Reaproveita a âncora de tempo do M3 |
| Perguntar à aula, com IA sobre a transcrição | Alto | G | Chama atenção, mas só depois do M4 |
| Compartilhar links com a comunidade | Médio | M | Pode virar mais um feed; precisa de curadoria |
| Certificado de conclusão | Médio | P | Fecha o ciclo do LMS; bom primeiro extra |
| Arquivos para baixar na aula | Médio | P | Exige configurar armazenamento no deploy |
| Quiz simples por módulo | Médio | M | Só se ajudar a aprender, não para dar nota |
| Trilhas com vários cursos | Médio | M | Pouco útil com só 2 cursos no seed |
| Tela para criar incidentes | Médio | M | Na POC eles vêm do seed. Só vale se alguém além do autor for escrever casos |
| Mude minha opinião: votar em um dilema, ler os argumentos e poder mudar o voto | Médio | M | Bom para discutir trade-offs, mas fica vazio com pouca gente |
| Clube do livro | Baixo | M | Esperar uma hipótese mais clara |

## Fora do escopo

| Item | Motivo |
|---|---|
| Pagamento e assinatura | Problema já resolvido por serviços prontos |
| Migração de dados de outra plataforma | Não ajuda a testar a hipótese |
| Chat e mensagens diretas | Compete com a discussão ligada à aula |
| Hospedagem própria de vídeo | O YouTube basta; em produção, usar um serviço com URLs assinadas |
| App mobile | O site responsivo atende a POC |
| Painel administrativo geral | A gestão de cursos cobre o conteúdo; usuários, moderação e o papel de admin ficam no console |
| Ranking, ligas, pontos, níveis e conquistas | Premiam volume e tempo livre, e desanimam quem acabou de entrar |
| Sequência semanal, missão da turma e contagem de pessoas ajudadas | Infantis e clichês para devs sêniores: premiam a presença, não o interesse pelo problema |

## Decisões

| Data | Decisão |
|---|---|
| 2026-12-23 | Vídeos públicos do YouTube no lugar de hospedagem própria |
| 2026-12-23 | Sem migração de dados de outra plataforma |
| 2026-12-23 | Gamificação entra em versão pequena: sequência semanal no M4, reconhecimento no M5 |
| 2026-12-23 | Monólito modular, mesmo sendo mais do que uma POC exige: o objetivo é aprender o padrão |
| 2026-12-23 | Módulos em `packs/` com `packs-rails` e `packwerk`, no lugar de Rails Engines, por exigir menos configuração |
| 2026-12-23 | Cursos são criados pela tela (M2), não só pelo seed; o seed continua para a demonstração |
| 2026-12-24 | Pack técnico `platform` para as classes base, porque o Packwerk não aceita ciclo entre os módulos e a aplicação |
| 2026-12-24 | Perfil e encaixe da discussão ficam na aplicação principal, junto com a home |
| 2026-12-24 | Um fórum por curso, no lugar de um fórum geral: só matriculados, instrutores do curso e admin veem as aulas e o fórum. A regra fica mais simples; em troca, há menos gente para responder |
| 2026-12-24 | Papel de admin: só ele cria cursos e escolhe os instrutores |
| 2026-12-24 | Instrutor é um vínculo com o curso, não um papel da conta. Um curso pode ter vários, todos com as mesmas permissões e sempre com acesso |
| 2026-12-24 | Lives ficam em `Learning`, na tabela `learning_live_sessions` |
| 2026-12-24 | Versões mais recentes, controladas pelo Mise: Ruby 4.0 e Rails 8.1 |
| 2026-12-24 | Sequência semanal, e não diária como no Duolingo: as aulas são mais longas e o público tem pouco tempo, então uma sequência diária quebraria rápido |
| 2026-12-24 | Responder à pergunta de outra pessoa também garante a semana: quem já terminou os cursos continua tendo como manter a sequência, e ela passa a incentivar a ajuda |
| 2026-12-24 | A sequência fica em `Recognition`, que passa a nascer no M4: `Learning` não pode conhecer as respostas de `Community` |
| 2026-12-24 | A gamificação passa a ser um diferencial da POC, com três mecânicas: sequência semanal, missão da turma e impacto. Substitui a versão pequena de 2026-12-23, e o M5 vira essencial |
| 2026-12-24 | Sem pontos e conquistas: a missão e o impacto entram no lugar, porque mostram um resultado concreto |
| 2026-12-24 | `Recognition` pode consultar `Community`, para saber quais perguntas estão em aberto e quem foi ajudado. Não cria ciclo, porque `Community` não conhece `Recognition` |
| 2026-12-24 | A missão da turma é automática, sem configuração de admin ou instrutor: ninguém precisa lembrar de criar a meta toda semana |
| 2026-12-24 | Regras de trabalho com o Claude ficam no [CLAUDE.md](CLAUDE.md): ele escreve o código e explica os conceitos novos, e faz commits locais em uma branch por funcionalidade |
| 2026-12-24 | Regras de negócio nos models, no estilo padrão do Rails, no lugar de uma classe por caso de uso |
| 2026-12-24 | Testes automatizados só unitários, para regras de negócio. Sem testes e2e: as telas são verificadas pelo MCP do Playwright. Em troca, nenhum teste acusa um controller que esqueça de conferir a permissão |
| 2026-12-24 | Verificação de código privado antecipada do M3 para o M1, porque `Learning` já usa `Identity` desde lá |
| 2026-12-24 | Recuperação de senha por e-mail adiada, para não depender de um serviço de envio e de um domínio agora. Em troca, quem esquece a senha depende de uma redefinição pelo terminal |
| 2026-12-24 | Hospedagem decidida depois: o M0 é construído e verificado na máquina local, e o deploy fica pendente |
| 2026-12-24 | Repositório público no GitHub, `community-poc`, com a `main` protegida pelo CI |
| 2026-12-24 | Cadastro aberto, senha de no mínimo 8 caracteres e sessão que acaba após 7 dias sem uso |
| 2026-12-26 | A sequência semanal serve para trazer a pessoa de volta. Para não ser só cobrança, o aviso leva uma ação concreta: a sequência define quando chamar, e a hipótese define para quê. A hipótese foi reescrita com isso |
| 2026-12-26 | E-mail de sexta-feira entra no M4 no lugar da "Próxima live", porque o aviso na tela só alcança quem já voltou sozinho. A tabela `learning_live_sessions` deixa de existir no plano, o que substitui a decisão de 2026-12-24 sobre lives |
| 2026-12-26 | O e-mail fica em `Recognition`, que já conhece a sequência e pode consultar os outros módulos. Quem já perdeu a sequência não recebe nada |
| 2026-12-28 | A gamificação passa a ser o próprio problema, e não uma recompensa: incidente da semana, "decida antes de ver" e desafio com restrição. Saem a sequência semanal, a missão da turma e o impacto, por serem infantis e clichês para devs sêniores. Substitui as decisões de gamificação de 2026-12-23, 2026-12-24 e 2026-12-26 |
| 2026-12-28 | Sem pontuação, tempo ou nomes no resultado do incidente e da decisão: a pessoa compara o raciocínio, não o desempenho |
| 2026-12-28 | `Practice` entra no lugar de `Recognition`, que não chegou a ser construído, e não depende de `Community` |
| 2026-12-28 | A decisão no vídeo fica em `Learning`: é conteúdo da aula, escrito pelo instrutor, e pausa o player |
| 2026-12-28 | Incidentes e desafios são abertos a todos os membros, sem matrícula, para juntar mais gente em cada um. Podem indicar um curso relacionado |
| 2026-12-28 | Incidentes e desafios vêm do seed; só a decisão no vídeo tem tela de criação, porque depende do curso de cada instrutor |
| 2026-12-28 | O e-mail de sexta-feira, que dependia da sequência, dá lugar a um e-mail de segunda-feira com o incidente da semana. Sem ele, nada chamaria quem não abre a plataforma, e a hipótese depende disso |
| 2026-12-28 | O e-mail fica em `Practice`, vai para todos os membros que não concluíram o incidente e leva só essa ação. Os eventos entre módulos saem do plano, porque nada mais os usa |
| 2026-12-28 | O perfil sai do plano: só mostrava o impacto e a sequência. "Me ajudou também" sai junto; a resposta aceita continua no M3 |
| 2026-12-28 | Nova ordem dos marcos: o incidente e "Sua semana" sobem para o M2, e a gestão de cursos desce para o M4. A hipótese aparece cedo, mesmo que o projeto pare antes do fim. Em troca, os cursos vêm só do seed até o M4. Os números de marco nas decisões anteriores são os da ordem antiga |
| 2026-12-28 | O e-mail de segunda-feira vai para "Ideias para avaliar", porque o envio real depende do deploy e da confirmação de endereço. Em troca, nada chama quem não abre a plataforma: a POC mostra o motivo para voltar, não o convite. Substitui as duas decisões do mesmo dia sobre esse e-mail; os eventos entre módulos continuam fora do plano |
| 2026-12-28 | O desafio vai para "Ideias para avaliar": repete a mecânica do incidente e pede mais tempo do que a hipótese supõe. `Practice` fica só com o incidente |
| 2026-12-28 | O deploy sai do M0 e entra no M6, junto com a escolha da hospedagem |
| 2026-12-28 | As datas dos incidentes no seed são relativas ao dia em que ele roda, para a demonstração não cair em uma semana sem incidente |
| 2026-12-28 | O ID do vídeo fica em `external_video_id`, e não em `youtube_id`, para a coluna continuar valendo se o provedor mudar, para o Panda Video, por exemplo. A coluna que diz qual é o provedor só entra quando houver um segundo |
| 2026-12-28 | `accepted_answer_id` tem chave estrangeira e volta a ser nulo se a resposta for apagada |
| 2026-12-28 | "Sem resposta", no filtro do fórum e nas contagens, é a pergunta sem nenhuma resposta, e não a que ainda não tem resposta aceita. Em troca, uma pergunta com respostas que não resolveram deixa de aparecer no filtro |
| 2026-12-28 | A comunidade ganha um espaço geral, aberto a todos os membros, e mantém o fórum de cada curso. Substitui a decisão de 2026-12-24 sobre um fórum por curso, só na parte que descartava o geral. Sem ele, quem acabou de criar a conta não vê nenhuma conversa. Em troca, há dois lugares para perguntar: dúvida de aula vai para o curso, o resto vai para o espaço geral |
| 2026-12-28 | Primeiro acesso com três etapas opcionais, que dá para preencher depois. A apresentação da pessoa volta para o plano, sem página de perfil: aparece junto do que ela escreve. O que quer aprender, em que pode ajudar e o tempo servem para montar Sua semana. O tempo só a própria pessoa vê |
| 2026-12-28 | A lista de assuntos é fixa e fica em `Identity`, porque interesses, cursos e conversas usam a mesma, e os outros módulos já dependem dele. Começa com PostgreSQL, Filas e jobs, Arquitetura, Observabilidade, Testes e Rails |
| 2026-12-28 | O primeiro acesso entra no M2 e o espaço geral no M3, e os dois passam a esforço grande. O corte por falta de tempo continua vindo do fim |
| 2026-12-28 | A página do curso mostra duas conversas do fórum, no lugar da contagem de perguntas sem resposta, e o catálogo mostra quantas pessoas esperam ajuda: gente conversando convida mais do que um número. A contagem de perguntas fica só na Gestão de cursos, onde serve de lista de trabalho. Em troca, o catálogo faz um pedido a mais por curso da pessoa |
| 2026-12-28 | A coluna `topic` do curso entra no M2, junto com `Identity.topics`, a lista que ela usa |
| 2026-12-28 | A aula de vídeo guarda o nome do canal, e a página mostra "Vídeo de <canal> no YouTube" com link. O crédito do próprio player some quando ele não carrega |
| 2026-12-28 | Cada módulo tem o próprio seed, em `packs/<módulo>/db/seeds.rb`, chamado pelo da raiz. Um só arquivo na raiz usaria código privado dos módulos. As contas de instrutor têm nomes fictícios e uma senha aleatória que ninguém vê |
| 2026-12-28 | O seed do M1 tem 2 cursos e 8 vídeos em português e inglês: PostgreSQL (índices e planos de execução) e Rails (filas, Hotwire e arquitetura) |
| 2026-12-28 | Aula de texto em parágrafos simples, sem Markdown, que exigiria uma gem. Dá para rever no M4, junto com o editor |
| 2026-12-28 | O M2 é construído em duas partes: primeiro o incidente e Sua semana, depois o primeiro acesso |
| 2026-12-28 | Os 3 incidentes do seed são: checkout lento por estatísticas atrasadas no PostgreSQL, cobrança em dobro por chave de idempotência gerada a cada tentativa do job, e disco cheio por um slot de replicação sem uso. O `EXPLAIN` do primeiro saiu de uma execução real no PostgreSQL 18 |
| 2026-12-28 | O diagnóstico é confirmado em uma página feita no servidor, e não em uma caixa do navegador, para funcionar sem JavaScript. Em troca, é um clique e uma página a mais |
| 2026-12-28 | Rodar o seed de novo em outra semana não move as datas dos incidentes: mover devolveria como "da semana" um caso que a pessoa já resolveu. Em troca, uma semana depois não há incidente novo, a não ser recriando o banco com `bin/setup --reset` |
| 2026-12-28 | As investigações de exemplo ficam em 8 contas fictícias, criadas pelo seed de `Identity` com senha aleatória. Sem contas próprias, elas ocupariam os IDs de pessoas reais, que veriam o incidente como já feito |
| 2026-12-28 | A contagem no resultado inclui a própria pessoa: "3 DE 8" conta com ela |
| 2026-12-28 | Os incidentes anteriores ficam na página Incidentes, no menu de quem está logado, com o ponto em que a pessoa está em cada um |
| 2026-12-28 | Sua semana mostra só o curso em andamento com a atividade mais recente ou, sem nenhum, até 2 sugestões, para caber em uma tela de celular sem rolar. Sem curso em andamento, o bloco dourado é o do incidente ainda não concluído |
| 2026-12-28 | Tempo por semana em três faixas e "Prefiro não dizer". Só o corte de 1 hora muda Sua semana: o incidente vem antes de tudo, até ser concluído. As outras faixas dão uma resposta honesta a quem tem mais tempo |
| 2026-12-28 | "O que você faz" é texto livre de até 60 caracteres, porque uma lista de cargos não diria "backend em uma fintech" |
| 2026-12-28 | Concluir a última etapa encerra o aviso do primeiro acesso, mesmo com respostas em branco: quem chegou ao fim já decidiu não responder. Contas criadas antes também veem o aviso |
| 2026-12-28 | Um curso pode ficar sem assunto e, nas sugestões, vem depois dos assuntos escolhidos. No seed, um curso é de PostgreSQL e o outro, de Rails |
| 2026-12-28 | O cartão do primeiro acesso acompanha o que a pessoa digita, com um controller Stimulus na pasta nova `packs/identity/app/javascript` |
| 2026-12-28 | O M3 é construído em duas partes: primeiro o espaço geral, depois a discussão na aula, o fórum do curso e as conversas em Sua semana |
| 2026-12-28 | Editar e apagar o que a pessoa escreveu entram no M3, mesmo fora da lista original, como última fatia da primeira parte |
| 2026-12-28 | O espaço geral é ordenado pela atividade mais recente: a última resposta ou, sem nenhuma, o começo da conversa. Em troca, uma conversa antiga volta ao topo com uma resposta nova. A ordem do fórum do curso é decidida na segunda parte |
| 2026-12-28 | Conversas e respostas aceitam Markdown em um conjunto fechado: código, negrito, itálico, listas, citação e links. A gem `commonmarker` só é usada em `Community`. O banco guarda o texto como foi escrito, e o HTML é feito ao mostrar |
| 2026-12-28 | Texto de até 5.000 caracteres. O campo não corta o que passa disso: a pessoa colaria um log e perderia o fim sem saber. O servidor recusa e devolve o texto inteiro |
| 2026-12-28 | A mesma pessoa não publica duas vezes o mesmo texto no mesmo lugar: um índice único leva à conversa que já existe. Cobre clique duplo e reenvio |
| 2026-12-28 | O tempo real roda em memória, com o adaptador `async` do Action Cable, para um só processo do app. O do PostgreSQL encerra o app inteiro se perder a conexão que escuta o banco, e recusa mensagens a partir de 8.000 bytes. Em troca, um segundo processo não receberia os avisos: rever no M6 |
| 2026-12-28 | O canal só avisa que a conversa mudou, sem texto nem nome, e cada navegador busca as respostas com a própria sessão. O mesmo HTML para todos não saberia quem pode aceitar ou editar. Vale também para a discussão da aula |
| 2026-12-28 | O que a página faz sozinha não renova os 7 dias da sessão: uma aba esquecida em uma conversa ativa nunca expiraria |
| 2026-12-28 | Se a sessão acaba com uma conversa aberta, a página e o texto ficam, com um aviso e o link para entrar em outra aba |
| 2026-12-28 | Os filtros e a página da lista ficam no endereço: `assunto`, `sem_resposta` e `pagina`. Um link enviado a outra pessoa abre a mesma lista. O que não vale é ignorado, e depois da última página vem a última |
| 2026-12-28 | As 12 conversas do seed são das contas fictícias, com datas nas duas semanas anteriores à que ele roda. Rodar de novo não muda nem duplica nada |
| 2026-12-28 | Apagar uma conversa apaga do banco também as respostas, de qualquer pessoa: fora de contexto elas não servem, e quem apagou não quer que vejam mais. Quem apaga confirma antes, em uma página que diz quantas são |
| 2026-12-28 | Editar deixa a marca "Editada", sem guardar as versões anteriores, que manteriam o texto que a pessoa quis tirar |
| 2026-12-28 | Em tela estreita, o menu abre por um botão, com o `popover` do navegador, que funciona sem JavaScript |
| 2026-12-28 | Na aula, a discussão fica abaixo do vídeo, e a lista de aulas continua ao lado: sobra mais largura para ler e escrever |
| 2026-12-28 | Todas as listas de conversas usam a mesma ordem, a da atividade mais recente, também na aula e no fórum do curso. Completa a decisão sobre a ordem do espaço geral |
| 2026-12-28 | A pergunta de aula e a conversa do espaço geral têm o mesmo endereço, `/comunidade/:id`. O acesso é conferido em um só lugar |
| 2026-12-28 | Sem sessão, o fim do vídeo e "Concluir aula" não levam mais à tela de entrar: a página fica, com um aviso e o link para entrar em outra aba. Sair dela apagaria uma pergunta sendo escrita |
| 2026-12-28 | O aviso de sessão encerrada passa de `Community` para `Identity`, como parte do contrato de autenticação, porque a aula também o usa |
| 2026-12-28 | O selo Instrutor aparece também nas perguntas, e não só nas respostas: quem ensina também pergunta. É calculado a cada exibição, e não gravado |
| 2026-12-28 | Editar uma pergunta de aula muda só o texto, e não o minuto: as respostas falam daquele trecho |
| 2026-12-28 | Clicar em `12:34` conta como avançar à mão: a posição é salva dali, com um atalho para voltar enquanto a página está aberta. Quem sai sem usar o atalho perde o ponto anterior |
| 2026-12-28 | Com menos de 1 minuto assistido depois de um salto, o fim do vídeo não conclui a aula: um clique em uma pergunta dos últimos segundos concluiria o curso de quem só foi ver o trecho |
| 2026-12-28 | O seed matricula contas fictícias nos dois cursos e cria 8 perguntas nas aulas. O minuto só aparece onde os capítulos publicados pelo autor do vídeo mostram o assunto naquele trecho |
| 2026-12-28 | "Responderam à sua pergunta" fica em Sua semana até a pessoa aceitar, responder de volta ou passarem 14 dias. Sem um fim, a mesma conversa ocuparia o primeiro lugar para sempre |
| 2026-12-28 | Em tela estreita, as conversas de Sua semana ficam abaixo do que já existia, ao rolar: em 375x667 não sobra espaço |
| 2026-12-28 | O minuto assistido depois de um salto fica guardado no navegador, para quem espia o fim do vídeo não concluir a aula na visita seguinte. Em outro aparelho a conta não existe: guardá-la no servidor pediria uma coluna nova |
| 2026-12-28 | O M4 é construído em duas partes: primeiro criar, montar, publicar e corrigir um curso; depois o que mexe com quem já é aluno: reordenar, trocar a equipe, arquivar e a contagem de perguntas |
| 2026-12-28 | O papel fica na coluna `role`, com `member` ou `admin`, e só muda pelo console. O seed não cria admin, porque ninguém vê a senha das contas dele. Como fazer isso em produção fica para decidir até o M6 |
| 2026-12-28 | O admin tem acesso a todos os cursos, mas Sua semana só mostra a ele conversas dos cursos em que é matriculado ou instrutor: as dos outros tomariam o lugar das dele |
| 2026-12-28 | A busca de instrutor acha por parte do nome ou pelo e-mail inteiro, e nunca mostra o e-mail. Parte de um e-mail não acha ninguém |
| 2026-12-28 | Título de até 120 letras e descrição de até 1.000. O servidor recusa o que passa disso e devolve o texto inteiro |
| 2026-12-28 | O formulário que cria um curso, um módulo ou uma aula leva um código feito pelo servidor, único no banco. Um reenvio encontra o que já foi criado e fica com o que foi enviado por último. Um título único não serviria: dois cursos podem ter o mesmo título de propósito |
| 2026-12-28 | As telas da Gestão em que se escreve usam o controller `learning--writing`: se o servidor falha ou não responde, a página e o texto ficam, com um aviso |
| 2026-12-28 | A aula de texto é escrita em Markdown, com as mesmas marcações das conversas: uma aula de programação precisa de bloco de código. O renderizador passa de `Community` para `Platform`, como `Markdown`, o único lugar que usa a gem `commonmarker`. Substitui a decisão sobre parágrafos simples |
| 2026-12-28 | O texto de uma aula tem até 20.000 letras, e o título de módulo ou de aula, até 120 |
| 2026-12-28 | No editor do curso, cada ação troca só os blocos que mudaram, com Turbo Frames e Turbo Streams. Trocar a página apagaria uma aula sendo escrita em outro lugar dela |
| 2026-12-28 | Uma aula de vídeo pode ser salva mesmo que a prévia não toque; a tela avisa. Só o navegador sabe se o vídeo tocou, e um bloqueador de anúncios impediria salvar um vídeo bom |
| 2026-12-28 | Quem cria a aula digita o nome do canal, para não fazer mais um pedido ao YouTube |
| 2026-12-28 | Uma confirmação da Gestão envia o que mostrou, e o servidor compara com o que existe agora. Se mudou, nada acontece, e ela volta com a lista atual |
| 2026-12-28 | Matricular alguém e mudar o estado do curso travam o curso: sem isso, uma pessoa poderia se matricular em um curso que voltava para rascunho naquele instante |
| 2026-12-28 | Uma aula com progresso de algum aluno não é apagada, nem troca de vídeo ou de tipo. O título, o texto e o nome do canal continuam editáveis. Sem progresso, ela pode sair ou trocar de vídeo em qualquer estado do curso |
| 2026-12-28 | Remover a única aula que faltava a um aluno conclui o curso dele: sem isso, ele ficaria preso em um curso que já terminou |
| 2026-12-28 | Duas pessoas editando a mesma aula: vale o último envio. A equipe é pequena, e avisar pediria controle de versão |
| 2026-12-28 | O seed só cria os cursos em um banco sem nenhum curso. Completar o que falta desfaria o que alguém editou ou removeu pela tela |
| 2026-12-28 | Uma aula arquivada pode ser restaurada, no fim do módulo dela: sem isso, um clique errado em um curso com alunos só se desfaria no console. Quem concluiu o curso sem ela, enquanto ela estava fora, volta a tê-lo em andamento, mesmo tendo feito todas as outras aulas |
| 2026-12-28 | Um módulo com aulas já começadas não sai do editor: as aulas dele são arquivadas, e os alunos deixam de vê-lo. O histórico das aulas depende dele |
| 2026-12-28 | Para os outros módulos, uma aula arquivada é como uma que não existe: `Learning.lessons` não a traz, e o fórum mostra "Aula removida", sem `Community` mudar |
| 2026-12-28 | No editor, uma mudança em outro bloco atualiza a lista de módulos sem recriá-la: um formulário aberto fica como está, com o que foi escrito. Uma pergunta aberta fecha, porque pode falar de algo que mudou |
| 2026-12-28 | Uma aula já começada pode trocar de vídeo, com uma confirmação que vale só para aquele vídeo: a posição de todos volta ao início, sem volta. Substitui a decisão que proibia a troca |
| 2026-12-28 | Uma pergunta com minuto guarda de que vídeo ele é. Se a aula trocou de vídeo, o minuto aparece com "do vídeo anterior", sem link: apagá-lo perderia o que a pessoa marcou, e o link abriria o trecho errado |
| 2026-12-28 | O vídeo entra no índice único da pergunta de aula: o mesmo texto no mesmo minuto de outro vídeo é outra pergunta |
| 2026-12-28 | Mudar a ordem envia só o item e o que fica depois dele. Enviar a lista inteira apagaria o que outra pessoa mudou no mesmo instante |
| 2026-12-28 | Arrastar é feito com os eventos de ponteiro do navegador, sem biblioteca: servem para mouse e dedo. "Subir" e "Descer" fazem o mesmo pelo teclado |
| 2026-12-28 | Retirar um instrutor não pede confirmação: o acesso some na hora, e adicionar a pessoa de novo desfaz |
| 2026-12-28 | "Publicar" envia o estado que a página mostrava. Sem isso, uma aba antiga com "Rascunho" traria de volta ao catálogo um curso que outra pessoa arquivou |
| 2026-12-28 | Apagar um rascunho deixa as perguntas dele no banco, sem aparecer: `Learning` não conhece `Community`, e só quem ensina ou é admin pergunta em um rascunho |
| 2026-12-29 | A pergunta de uma decisão abre logo abaixo do vídeo, com o player à vista, e tocar por ele também segue. Os termos do YouTube não permitem nada na frente do player nem exigir uma ação para continuar o vídeo. Substitui o painel sobre o vídeo |
| 2026-12-29 | A decisão guarda de que vídeo é e só vale enquanto a aula tem aquele: ela some com a troca e volta, com as respostas, se o vídeo voltar. Substitui o arquivamento na troca, que perderia tudo de quem trocou por engano |
| 2026-12-29 | Responder a uma decisão conta como começar a aula: sem isso, remover a aula apagaria as respostas |
| 2026-12-29 | A resposta diz que pergunta e opções a página mostrava, e o servidor recusa se mudaram: um voto não pode ir para uma pergunta que a pessoa não leu |
| 2026-12-29 | O seed cria 3 decisões, uma no curso de PostgreSQL e duas no de Rails, com respostas das contas fictícias. Só um dos 8 vídeos tem capítulos publicados pelo autor, então o minuto de cada uma foi conferido no que é dito nele: fica segundos antes de o vídeo tratar do assunto. As três aulas já nascem começadas: podem ser arquivadas, não apagadas |
| 2026-12-29 | Uma decisão arquivada não volta: dá para criar outra no mesmo minuto |
| 2026-12-29 | A pergunta de uma decisão tem até 300 letras, e cada opção, até 120: cabem na tela do celular sem rolar muito |
| 2026-12-29 | "Sua semana" passa a se chamar "Início", e recebe a pessoa pelo nome. As decisões anteriores usam o nome antigo; no código, `WeeksController` e `weeks/` continuam |
| 2026-12-29 | Um mapa dos dias em que a pessoa contribuiu entra no Início, entre o M5 e o M6. Ele mostra o que ela já fez, só para ela, e não cobra presença: sem sequência, meta, pontos ou comparação, que continuam fora do escopo |
| 2026-12-29 | O mapa lê as datas que cada módulo já grava, em vez de uma tabela de histórico: o que foi apagado some sozinho, e nada precisa ser preenchido para trás |
| 2026-12-29 | Só a aula concluída conta no mapa. Os dias em que a pessoa viu parte de uma aula não são guardados: contar cada dia de vídeo aproxima o mapa de premiar presença |
| 2026-12-29 | No mapa, uma conversa respondida e um incidente contam uma vez por dia: responder em várias mensagens ou abrir as pistas uma a uma não rende mais |
| 2026-12-29 | A página Cursos destaca um curso e mostra os outros em cartões com capa. A descrição e as aulas ficam na página do curso: na lista, elas faziam os cursos parecerem iguais. O destaque segue as regras do Início, para as duas telas não sugerirem cursos diferentes |
| 2026-12-29 | A capa de um curso é um desenho do assunto dele, feito no código, e não uma imagem enviada: todo curso criado pela Gestão já nasce com uma, sem armazenamento de arquivos. Em troca, dois cursos do mesmo assunto têm a mesma capa |
| 2026-12-30 | Uma conversa aberta ocupa a página inteira, sem a lista ao lado: com as duas juntas, era difícil saber o que era do post. O campo de resposta vem antes das respostas, para não ser preciso rolar até o fim. Elas continuam da mais antiga para a mais nova, porque uma costuma continuar a anterior |
| 2026-12-30 | A página da aula muda entre o M5 e o M6: quem assistia perdia o vídeo de vista para participar da discussão |
| 2026-12-30 | Na aula, as perguntas vêm antes do formulário, que abre por um botão. O texto não publicado fica na página enquanto ela estiver aberta, também ao cancelar ou abrir outra pergunta |
| 2026-12-30 | Na aula, o vídeo fica pequeno ao lado de quem rola a página, no lugar da lista de aulas. O player nunca sai do lugar no HTML: só o CSS muda, porque mover o `iframe` o recarregaria |
| 2026-12-30 | A pergunta aberta na aula fica diferente das conversas do fórum e do espaço geral: sem bloco, e com o campo de resposta depois das respostas |
| 2026-12-30 | Com o vídeo pequeno, a decisão em que ele para fica na lista, com um aviso abaixo do vídeo, para não tirar do lugar quem está lendo |
| 2026-12-30 | Em tela estreita, o vídeo pausa quando um botão da página leva a pessoa dele para a discussão: tocando fora da tela, ele poderia concluir a aula sem ninguém assistir |
| 2026-12-30 | "Esconder aulas" fica em um cookie, e não no banco: é uma preferência de tela. O servidor o lê, para a aula já abrir sem a lista |
| 2026-12-30 | Com as aulas escondidas, o conteúdo tem a largura do vídeo, e ele não fica pequeno ao rolar a página: o vídeo pequeno precisaria de uma coluna livre, e o conteúdo parecia cortado ao lado dela |
| 2026-12-30 | A conversa aberta usa a largura da página, como a lista de onde a pessoa vem, e não mais uma coluna de 760px. O texto continua com até 72 caracteres por linha, para não cansar a leitura |
| 2026-12-30 | O incidente passa a ser investigado em grupo, antes do M6: uma pista por dia, no mesmo dia para todos, e um quadro em que os membros se ajudam |
| 2026-12-30 | A causa real do incidente da semana aparece para todos na segunda-feira seguinte, e não mais logo depois do diagnóstico de cada um: quem termina cedo não estraga o caso e continua ajudando. Em troca, a pessoa espera pela resposta. Vale quando o marco "Incidente em grupo" for construído |
| 2026-12-30 | No quadro de evidências, quem escreve aparece com o nome e o que faz. O quadro fica em `Practice`, só abre depois do palpite e vira só leitura quando a causa sai; quem chega a um caso antigo o vê depois do próprio diagnóstico |
| 2026-12-30 | As contagens do resultado só aparecem a partir de 5 pessoas: em um grupo menor, elas e os nomes do quadro revelariam o palpite de alguém. Se todos escolherem a mesma causa, ainda dá para deduzir |
| 2026-12-30 | O aviso de que a causa saiu fica no Início até a pessoa abrir o resultado, sem prazo |
| 2026-12-30 | Do palpite, o banco guarda só o primeiro e o atual: basta para contar quem mudou de ideia. Os do meio se perdem |
| 2026-12-30 | No M6, cada visitante da demonstração tem a própria conta, já com um palpite no incidente da semana anterior: assim ele vê o aviso, a causa e o quadro, com o caso da semana ainda por investigar |

## Em aberto

- [ ] Qual é a data limite para apresentar?
- [ ] Quantas horas por semana cabem até lá?
- [ ] Onde publicar o app? Decidir até o M6
- [ ] Se o e-mail de segunda-feira entrar: qual serviço de e-mail usar, e como confirmar o endereço no cadastro? Hoje dá para criar conta com o e-mail de outra pessoa
- [ ] Como dar o papel de admin em produção? Decidir até o M6
- [ ] Qual é o nome do projeto?
