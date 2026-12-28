# M0. Base no ar

**Approved**: 2026-12-28 - user: "plano aprovado, mas executarei em outro chat"
**Settled mid-build:** none
**Review:** sent at bd82d7b
**Fix pass:** done - F1: o endereço de volta guardado no cookie passa a ser medido em bytes do JSON, com limite de 1.500, e um endereço longo com muitos `&` leva a `/entrar` em vez de dar erro 500
**Break the plan:** round 1 - critical: 0, high: 5 - (1) o limite de tentativas ignorava maiúsculas no e-mail e, no Render, todos dividiriam o IP: e-mail normalizado no critério 14, o resto anotado para o deploy; (2) esquecer a senha trancava a conta e a sessão não acabava: critérios 15 e 13; (3) deploy manual furava o CI: `main` protegida, critério 21; (4) formulário perdido com o app dormindo e (5) migrations e conexão do Neon: saíram com o deploy, por decisão do usuário (Q2)

## Problem

Hoje o projeto é só documentação. Ninguém consegue abrir, criar conta ou ver nada, e nenhuma das apostas do ROADMAP foi exercitada: a divisão em módulos existe no papel, e nada acusa quando ela é violada. Quem paga é o próprio autor: cada marco seguinte depende dessa base, e um erro nela aparece tarde. A fonte não traz medidas desse custo.

Quando isto for entregue, uma pessoa cria conta, entra e sai do app rodando na máquina local, e um módulo que use outro sem declarar deixa o CI vermelho.

## Must never

| Must never | Mechanism | Criterion |
| --- | --- | --- |
| existirem duas contas com o mesmo e-mail | e-mail normalizado no model e índice único em `identity_users.email` (door 1) | 3 |
| a senha ficar legível no banco ou no log | `has_secure_password` guarda só o hash; `filter_parameters` cobre `passw` | 5 |
| a tela de login revelar quem tem conta | `Identity::User.authenticate_by`, com uma só resposta para os dois casos | 8 |
| a sessão continuar valendo depois do logout | a sessão é uma linha em `identity_sessions` (door 2), apagada ao sair | 11 |
| o login levar a pessoa para um site de fora | `Identity::ReturnPath` só aceita caminho interno | 10 |
| uma versão com CI vermelho ir para o ar | `main` protegida no GitHub: sem CI verde não há merge. Ainda não há deploy; quando houver, ele sai só da `main` | 21 |
| um segredo entrar no Git | `config/master.key` e `.env*` no `.gitignore`; valores só no ambiente | 22 |
| as tentativas de um estranho bloquearem o login dos outros | o limite do login combina o e-mail normalizado e o IP | 14 |
| uma sessão esquecida em um computador alheio valer para sempre | `Identity::Session` expira após 7 dias sem uso | 13 |

## External behavior

| Behavior relied on | Verified by | Evidence |
| --- | --- | --- |
| `packs-rails` 0.1.1 carrega models, controllers, views, `app/public` e rotas de `packs/` com Ruby 4.0.10 e Rails 8.1.4.1 | sandbox | 2026-12-24, app descartável: `zeitwerk:check` passou e `GET /entrar` respondeu 200 a partir do pack |
| `packwerk` 3.4.0 sai com código 1 em dependência não declarada (`check`) e em ciclo (`validate`) | sandbox | 2026-12-24, as duas violações provocadas; ambas com `exit 1` |
| `packwerk check` não acusa uso de código privado de outro módulo | sandbox | 2026-12-24, a aplicação usou `Identity::User` e o resultado foi `exit 0`; é o limite que o ROADMAP deixa para o M1 |
| `bin/rails test` sozinho não roda os testes dos packs e sai com sucesso | sandbox | 2026-12-24, "0 runs", `exit 0`; com `packs/*/test`, 2 testes |
| `rate_limit` do Rails responde 429 depois do limite, usando `memory_store` | sandbox | 2026-12-24, limite 3: a quarta requisição deu 429 |
| o GitHub grátis permite proteger a `main` e exigir o CI em repositório público | doc | https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-protected-branches/about-protected-branches |

## Shape

Reaproveita o que o Rails 8.1 já traz (`has_secure_password`, `authenticate_by`, `rate_limit`, `bin/ci`) e o desenho do gerador de autenticação dele, adaptado aos packs, no lugar de uma gem como Devise. As regras que mudam um resultado (validade da conta, normalização do e-mail, credencial, sessão, caminho de retorno) ficam nos models de `Identity`, onde os testes unitários de `packs/identity/test` alcançam. O limite de tentativas e os redirecionamentos ficam no controller e são conferidos no navegador, porque o projeto não tem testes de requisição.

1. navegador `POST /cadastro` ou `POST /entrar` -> `Identity::ApplicationController` (door 4) - aplica o limite de tentativas e repassa os campos
2. `Identity::User` (door 1) - valida e grava a conta, ou confere a credencial
3. `Identity::Session` (door 2) - grava a sessão deste navegador; o cookie assinado leva só o ID dela
4. `Identity::ReturnPath` (new) - decide para onde voltar: o caminho interno pedido antes, ou `/`
5. navegador `GET /` -> `WeeksController` (new) - inclui `Identity::Authentication` (door 3), que lê a sessão pelo cookie
6. out: `200` com o nome da pessoa, ou `302` para `/entrar`

```mermaid
sequenceDiagram
    participant N as navegador
    participant C as Identity::ApplicationController
    participant U as Identity::User
    participant S as Identity::Session
    participant R as Identity::ReturnPath
    participant W as WeeksController
    participant A as Identity::Authentication
    N->>C: 1. POST /cadastro ou /entrar
    C->>U: 2. cria a conta ou confere a credencial
    C->>S: 3. grava a sessão
    C->>R: 4. para onde voltar?
    C-->>N: 4. 303 e cookie assinado
    N->>W: 5. GET /
    W->>A: 5. quem está logado?
    A->>S: 5. busca pelo ID do cookie
    W-->>N: 6. 200 com o nome, ou 302 para /entrar
```

**Changes underneath**

| Front | What changes |
| --- | --- |
| domain | none - ainda não há código |
| stored data | nothing to migrate - o banco nasce aqui |
| readers | `docs/fluxos/sistema.md` ganha o contrato de `Identity::Authentication` (`authenticated?`, `current_user_id`, `current_profile`). `identity_sessions`, a recuperação de senha adiada e o deploy no M6 já estão nos documentos |
| shared code | none - nothing existing changes |

```mermaid
erDiagram
    identity_users ||--o{ identity_sessions : "abre"
```

New: `identity_users`, `identity_sessions` e a relação entre elas. One-way constraints: `identity_users.email` único (door 1).

```mermaid
stateDiagram-v2
    [*] --> SemSessao
    SemSessao --> Ativa : cadastro ou login
    Ativa --> Encerrada : clica em Sair
    Ativa --> Encerrada : 7 dias sem uso
    Ativa --> Encerrada : senha redefinida pelo responsável
    Encerrada --> [*]
```

## Surface

| Route | In | Out | Status | Who |
| --- | --- | --- | --- | --- |
| `GET /cadastro` | - | formulário | `200`, `302` para `/` | anyone; quem já entrou é redirecionado |
| `POST /cadastro` | `name`, `email`, `password` | redireciona, ou formulário com erros | `303`, `422`, `429` | anyone |
| `GET /entrar` | - | formulário | `200`, `302` para `/` | anyone; quem já entrou é redirecionado |
| `POST /entrar` | `email`, `password` | redireciona, ou formulário com a mensagem única | `303`, `422`, `429` | anyone |
| `DELETE /sair` | - | redireciona para `/entrar` | `303`, `302` | quem está logado; os demais vão para `/entrar` |
| `GET /` | - | Sua semana, versão provisória | `200`, `302` | quem está logado; os demais vão para `/entrar` |
| `GET /up` | - | página de saúde | `200` | anyone |

## Landing

| One-way door | Literal shape | Alternative rejected |
| --- | --- | --- |
| tabela `identity_users` | `id` bigint, `name`, `email` com índice único, `password_digest`, datas; tudo não nulo. `role` entra no M4, com a regra que o usa | `email_address`, nome do gerador do Rails - diverge do `sistema.md`; gravar o e-mail como digitado - `Ana@x` e `ana@x` virariam duas contas |
| tabela `identity_sessions` | `id` bigint, `user_id` com chave estrangeira (mesmo módulo), datas. Sem IP nem navegador | guardar só o `user_id` no cookie - o servidor não consegue encerrar a sessão; guardar IP e navegador, como o gerador - dado pessoal sem uso previsto |
| `Identity::Authentication`, contrato que todo módulo usa | concern em `packs/identity/app/public`: exige login por padrão, `allow_unauthenticated_access only:` abre exceção, e expõe `authenticated?`, `current_user_id` e `current_profile` (`Identity::Profile = Data.define(:id, :name)`). No M2, `Profile` ganha o que a pessoa faz e em que trabalha, sem mudar quem já o usa | expor `Current.user` - entrega um model para fora do módulo, contra a regra 3 |
| base dos controllers | `ApplicationController` em `platform`, sem login. Cada módulo tem a sua base, `<Modulo>::ApplicationController < ::ApplicationController`, que inclui `Identity::Authentication`; os controllers de `app/` incluem direto | incluir o login no `ApplicationController` de `platform` - cria o ciclo platform -> identity, que `packwerk validate` recusa |
| dependências do projeto | padrão do Rails 8.1 (`pg`, `puma`, `propshaft`, `importmap-rails`, `turbo-rails`, `stimulus-rails`, `bootsnap`, `tzinfo-data`; em desenvolvimento `debug`, `web-console`, `brakeman`, `bundler-audit`, `rubocop-rails-omakase`), mais `bcrypt`, `packs-rails` e `packwerk`. CSS puro com os tokens do DESIGN.md | Tailwind - um segundo lugar para os valores que o DESIGN.md já define; Devise - esconde o que o projeto quer ensinar; Solid Queue e Solid Cable - só têm uso a partir do M3 |
| endereços das páginas | em português (`/entrar`, `/cadastro`, `/sair`), com nomes em inglês no código (`login_path`) | `/session/new`, padrão do Rails - aparece para a pessoa em outro idioma |

- Nothing else in this change is hard to reverse

## Criteria

### S1: Criar conta e entrar no app local (P1)

Uma pessoa abre o app na máquina local, cria a conta e vê o próprio nome. Traz junto o projeto Rails, o Postgres no Docker, os packs `platform` e `identity` e o layout com os tokens.

**Acceptance Criteria**

1. WHEN um visitante preenche nome, e-mail e senha em `/cadastro` e clica em "Criar conta" THEN the system SHALL criar uma conta, abrir a sessão e mostrar `/` com o nome da pessoa e o botão "Sair"
2. The system SHALL gravar o e-mail sem espaços nas pontas e em minúsculas
   - ` Ana@X.com ` → `ana@x.com`
3. IF o e-mail já tem conta THEN the system SHALL responder 422 com "já está em uso" no campo, sem criar outra conta
   - `ANA@x.com` com `ana@x.com` existente → recusado; gravação direta que pula a validação → recusada pelo índice; dois envios ao mesmo tempo → uma conta, e o segundo recebe o erro no campo, não um 500
4. IF um campo é inválido THEN the system SHALL responder 422 com a mensagem em português junto do campo, mantendo nome e e-mail preenchidos e a senha vazia
   - nome vazio ou só espaços → recusado; `ana` como e-mail → recusado; senha com 7 caracteres → recusada, com 8 → aceita; senha com 72 bytes → aceita, com 73 → recusada
5. The system SHALL guardar a senha só como hash bcrypt e mostrar `[FILTERED]` no lugar dela no log
6. WHEN alguém sem sessão abre `/` THEN the system SHALL redirecionar para `/entrar`
7. The system SHALL mostrar todas as telas do M0 com os tokens do DESIGN.md, sem rolagem horizontal em 375px e em 1280px de largura
   - fundo `ink`, texto `paper`, um só botão `gold` por tela, cantos retos, erro em `error`, foco do teclado com contorno de 2px em `gold`; Geist e Geist Mono servidas pelo próprio app, sem requisição a outro domínio

### S2: Entrar, voltar para onde estava e sair (P1)

Quem já tem conta entra e sai com segurança.

**Acceptance Criteria**

8. IF o e-mail não existe ou a senha está errada THEN the system SHALL responder 422 com "E-mail ou senha incorretos", o mesmo texto nos dois casos, mantendo o e-mail preenchido
9. WHEN uma pessoa envia e-mail e senha corretos em `/entrar` THEN the system SHALL abrir uma sessão para este navegador e mostrar `/`
   - e-mail digitado como ` ANA@x.com ` → entra; a mesma conta em dois navegadores → duas sessões; o cookie é assinado, `HttpOnly` e `SameSite=Lax`
10. WHEN alguém sem sessão abre uma página protegida e depois entra ou cria conta THEN the system SHALL levar a pessoa àquela página, aceitando só caminhos internos
    - `/?de=teste` → volta para `/?de=teste`; endereço completo de outro site, `//fora.com`, `/\fora.com` ou vazio → `/`; um `POST` sem sessão não é guardado → `/`
11. WHEN a pessoa clica em "Sair" THEN the system SHALL apagar a sessão deste navegador e mostrar `/entrar`; a sessão dela em outro navegador continua
    - reenviar o cookie antigo depois de sair → `/entrar`
12. WHILE a pessoa está logada, WHEN ela abre `/entrar` ou `/cadastro` the system SHALL redirecionar para `/`
13. WHILE a pessoa não clica em "Sair" the system SHALL manter a sessão ativa, inclusive depois de fechar o navegador, até 7 dias sem uso
    - último uso há 6 dias → continua logada; há 8 dias → `/entrar`; cada dia de uso reinicia a contagem
14. IF um mesmo e-mail recebe a 11ª tentativa de login em 3 minutos a partir do mesmo IP THEN the system SHALL responder 429 com "Muitas tentativas. Tente de novo em 3 minutos."
    - `ana@x.com` e `ANA@x.com` contam juntos; outro e-mail no mesmo IP → continua podendo entrar; no cadastro, o limite é de 10 envios em 3 minutos por IP
15. WHEN o responsável pelo app roda `bin/rails identity:reset_password EMAIL=<e-mail>` THEN the system SHALL trocar a senha por uma provisória, mostrada uma só vez no terminal, e encerrar todas as sessões da conta
    - e-mail sem conta → código diferente de 0 e nada muda; a senha antiga deixa de valer

### S3: O CI protege as fronteiras (P1)

Quem quebra a divisão dos módulos descobre antes do merge.

**Acceptance Criteria**

16. WHEN alguém roda `bin/ci` THEN the system SHALL rodar estilo, segurança, `zeitwerk:check`, `packwerk check`, `packwerk validate` e os testes de `packs/*/test`, e sair com código 0 só se tudo passar
17. IF um módulo usa uma constante de outro sem declarar THEN `bin/ci` SHALL sair com código diferente de 0 e apontar o arquivo e o pacote que falta
    - `platform` usando `Identity::Profile` → falha; dependência em ciclo declarada → falha
18. IF um teste de um pack falha, ou nenhum teste de pack é executado THEN `bin/ci` SHALL sair com código diferente de 0
19. WHEN um commit chega à `main` ou a um pull request no GitHub THEN the system SHALL rodar as mesmas verificações no GitHub Actions
    - uma branch descartável com a violação do critério 17 → execução vermelha; a branch é apagada depois
20. WHEN alguém clona o repositório e segue o README THEN the system SHALL subir o app em `localhost:3000` com `mise install`, `docker compose up -d` e `bin/setup`
    - o Postgres do projeto usa a porta 5434 e um volume próprio, sem tocar no contêiner de outro projeto que já usa a 5433
21. IF o CI de um pull request falha THEN o GitHub SHALL recusar o merge na `main`
22. The system SHALL ler os segredos de produção do ambiente, sem nenhum segredo no histórico do Git
23. IF um endereço não existe ou ocorre um erro interno THEN the system SHALL mostrar uma página em português, com os tokens do DESIGN.md, sem detalhes técnicos
    - `/nao-existe` com as páginas de erro de produção ligadas → 404

## Out of scope

| Excluded | Why |
| --- | --- |
| Recuperação de senha por e-mail | adiada pelo usuário (Q1); até lá, vale a redefinição manual do critério 15 |
| Confirmação do e-mail no cadastro | mesmo motivo: exige envio de e-mail |
| Papel de admin e coluna `role` | M4 no ROADMAP |
| Primeiro acesso: `headline`, `current_work`, `weekly_time` e `onboarding_dismissed_at` em `identity_users`, tabela `identity_interests`, `Identity.topics` e `Identity.preferences` | M2 no ROADMAP. As respostas são opcionais, então entram depois sem afetar as contas já criadas. Até lá, o cadastro leva direto à página pedida ou a `/` |
| `Identity.profiles`, `admin?` e `search_profiles` | ninguém usa ainda; nascem em M1 e M4 com quem os chama |
| Catálogo e conteúdo de Sua semana | M1 e M2; em M0, `/` é provisória |
| Verificação de código privado (`packwerk-extensions`) | M1 no ROADMAP |
| Editar ou apagar a conta | nenhum documento pede |
| Deploy e escolha da hospedagem | adiados pelo usuário (Q2). No ROADMAP, o deploy está no M6. O que já se sabe: o Postgres grátis do Render é apagado após cerca de 44 dias; o web grátis dorme após 15 minutos e não rodaria um job semanal, se o e-mail de segunda-feira entrar; atrás do Cloudflare do Render é preciso configurar `trusted_proxies`, ou todos dividem o mesmo IP no limite de tentativas; no Neon, as migrations pedem a conexão direta |
| Filas e tempo real | a partir do M3 |

## Assumptions

| Assumption | Chosen default | Rationale | Confirmed? |
| --- | --- | --- | --- |
| Recuperação de senha no M0 | adiar, sem link na tela de login; o responsável redefine pelo terminal | evita um serviço de e-mail e um domínio | y |
| Onde publicar | fora deste plano | o usuário não quer decidir agora | y |
| Repositório e nome | GitHub, público, `community-poc`; na tela, "Community POC" | serve de portfólio; o README traz o aviso de estudo independente que o DESIGN.md pede | y |
| Cadastro | aberto, e avisa quando o e-mail já tem conta | sem e-mail de confirmação não há como esconder isso; o login não revela | y |
| Senha | mínimo de 8 caracteres, sem exigir símbolos | escolha do usuário | y |
| Duração da sessão | até sair ou ficar 7 dias sem uso | escolha do usuário | y |
| `/` no M0 | provisória: "Sua semana", o nome da pessoa e "Os cursos chegam em breve." Visitante vai para o login | o catálogo só existe no M1 | y |
| Componentes visuais de `platform` | só os usados no M0: botão, campo de formulário e aviso | etiqueta e barra de progresso nascem no M1 | y |

**Open questions:** none - all resolved or logged above.

## Answers

- Q1 recuperação de senha no M0: "Adiar (Recomendado)" - criteria 15 / Out of scope / AD-001
- Q2 onde publicar: "Não precisamos nos preocupar com isso agora" - Out of scope / AD-002
- Q3 repositório no GitHub: "Público, community-poc (Recomendado)" - criteria 19, 21 / Assumptions
- Q4 o que nunca pode acontecer: "A lista está completa" - criteria 3, 5, 8, 10, 11, 13, 14, 21, 22
- Q5 quem pode criar conta: "Qualquer pessoa com o link (Recomendado)" - criteria 1, 3
- Q6 regra de senha: "Mínimo de 8 caracteres" - criteria 4
- Q7 duração da sessão: "7 dias sem uso" - criteria 13
- Q8 página inicial provisória e só os componentes usados: "Sim (Recomendado)" - criteria 1, 6, 7 / Assumptions

## Differences from the source

| Source shows | Product shows | Confirmed |
| --- | --- | --- |
| `aluno.md`, seção 1: "esqueceu a senha" envia um link por e-mail (fonte corrigida em 2026-12-28) | nenhum link; redefinição manual pelo terminal | y - AD-001 |
| `ROADMAP.md`, M0: deploy de uma página simples, app publicado (fonte corrigida em 2026-12-28) | app na máquina local, com o CI no GitHub | y - AD-002 |

## Sources

- `ROADMAP.md`, marco M0 - binding - entregas e "Pronto quando"
- `docs/fluxos/aluno.md`, seção 1 - binding - campos do cadastro, mensagem de login, volta para a página pedida
- `docs/fluxos/sistema.md` - binding - nomes de tabela, API pública, dependências
- `DESIGN.md` - binding - tokens, tipografia, formas, contraste
