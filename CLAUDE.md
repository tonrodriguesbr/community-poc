# Community POC

Plataforma de comunidade e cursos em Rails, feita para aprender Rails, Hotwire e PostgreSQL. Monólito modular em `packs/`.

## Antes de começar

- **Escopo, marcos e estrutura de pastas:** [ROADMAP.md](ROADMAP.md). Leia o marco atual antes de planejar ou implementar.
- **Comportamento, permissões e casos de borda:** [docs/fluxos](docs/fluxos/README.md). Leia o fluxo da funcionalidade antes de implementá-la.
- **API pública, eventos, tabelas e índices:** [docs/fluxos/sistema.md](docs/fluxos/sistema.md). Leia antes de criar migration, evento ou chamada entre módulos.
- **Visual:** [DESIGN.md](DESIGN.md). Leia antes de criar ou mudar uma tela.

Se o pedido, o código e um documento se contradizem, pare e pergunte. Quando o comportamento mudar, atualize o documento no mesmo commit.

## Arquitetura

O Packwerk só vê constantes. As regras abaixo valem também onde ele não acusa nada.

1. **Fronteira:** de outro módulo, use só o que está em `app/public`. Isso vale para models, partials e SQL: uma consulta só toca tabelas do próprio módulo.
2. **Dependências:** a direção é a da tabela "Módulos" do ROADMAP. Rotas seguem a mesma direção. Quando um módulo precisa mostrar algo de outro que não pode conhecer, use um Turbo Frame em `app/views/slots/`.
3. **API pública:** recebe IDs e devolve `Data.define`, nunca um model. Para listas, é em lote (`Identity.profiles(ids)`).
4. **Dados entre módulos:** guarde só o ID, sem associação do Active Record e sem chave estrangeira. Toda tabela leva o prefixo do módulo (`learning_lessons`).
5. **Eventos:** publique depois do commit, só com IDs e `occurred_at` quando a data importa. Quem ouve apenas enfileira um job.
6. **Repetição:** uma ação que não pode contar duas vezes é garantida por índice único no banco, não só por validação.
7. **Falha isolada:** se `Community` ou `Practice` falhar, a aula, o progresso e a gestão de cursos continuam funcionando.
8. **`app/` e `Platform`** não têm regra de negócio.

## Regras de negócio

- Ficam nos models do módulo (`progress.complete!`). Crie uma classe Ruby separada só quando a regra envolver vários models.
- Controllers só autenticam, autorizam, chamam o model e respondem. Views, jobs e Stimulus também não decidem regra.
- Permissão é regra de negócio: a decisão fica no model ou na API pública, e o servidor a confere em toda ação. Acesso a aula, decisão no vídeo, discussão e fórum passa sempre por `Learning.course_accessible?`. Incidentes, desafios e o espaço geral da comunidade são abertos a todos os membros.

## Testes

- **Automatizados:** só testes unitários de regras de negócio, com Minitest, em `packs/<módulo>/test`. Cada regra, inclusive as de permissão, tem um teste que falha se ela quebrar, no mesmo commit da regra.
- **Sem testes e2e no repositório**, nem de back-end nem de front-end: nada de system tests, testes de requisição ou arquivos de teste do Playwright.
- **Front-end:** verifique cada tela criada ou alterada usando o app em execução pelo MCP do Playwright, como o usuário faria, incluindo o caminho de erro. Se o MCP não estiver disponível, diga que a tela não foi verificada.
- `bin/rails test` sozinho não roda os testes dos packs; inclua `packs/*/test`.
- Se um teste falhar, corrija o código. Só mude o teste quando a regra mudou, e diga qual.

## Pronto

Uma entrega está pronta quando:

1. os testes, `packwerk check` e `packwerk validate` passam;
2. as telas alteradas foram verificadas pelo MCP do Playwright;
3. está em commit na branch da funcionalidade;
4. você explicou os conceitos de Rails, Hotwire ou PostgreSQL que apareceram pela primeira vez, apontando para o código, e por que escolheu esse caminho em vez da alternativa mais comum.

## Limites

**Peça aprovação antes de:**

- adicionar gem, biblioteca JavaScript ou serviço externo;
- implementar algo fora do marco atual ou listado em "Fora do escopo" no ROADMAP;
- criar um módulo ou uma dependência entre módulos;
- silenciar uma violação do Packwerk (`package_todo.yml`, `enforce_*: false`);
- apagar dados, ou remover coluna ou tabela;
- fazer push, abrir PR, merge ou deploy.

Commits locais em uma branch por funcionalidade são livres. A `main` só recebe merge.

## Convenções

- **Idioma:** código, banco, eventos e commits em inglês; telas, documentos e explicações em português do Brasil.
- **Nomes:** "Módulo" de um curso é `Section` no código, nunca `Module`.
- **Visual:** cores, fontes e medidas vêm dos tokens do DESIGN.md. Se faltar um valor, proponha um token.
- **Datas:** a semana vai de segunda a domingo, em `America/Sao_Paulo`.
- **Decisões:** registre na tabela "Decisões" do ROADMAP, inclusive ao usar a skill `tlc-spec-lean`. O `.specs/STATE.md` fica só para as diferenças em relação a uma fonte visual, que o script da skill exige.
