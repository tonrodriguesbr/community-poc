# Community POC

Plataforma de comunidade e cursos em Rails, feita para aprender Rails, Hotwire e PostgreSQL. É um monólito modular: cada módulo fica em `packs/`, e o CI falha quando um usa outro sem declarar.

Hoje está no marco M2: além de fazer os cursos, dá para investigar um incidente de produção e dar um diagnóstico, e Sua semana segue o que a pessoa contou no primeiro acesso. O que vem depois está no [ROADMAP](ROADMAP.md).

> Estudo independente, sem vínculo com a marca de referência visual citada no [DESIGN.md](DESIGN.md).

## Rodar na sua máquina

Você precisa do [Mise](https://mise.jdx.dev), [ativado no terminal](https://mise.jdx.dev/getting-started.html), e do Docker.

```bash
mise install          # Ruby
docker compose up -d  # PostgreSQL, na porta 5434
bin/setup             # gems, banco e servidor
```

Um banco novo já nasce com dois cursos com três decisões nos vídeos, três incidentes e doze conversas de demonstração. Para colocá-los em um banco que já existia: `bin/rails db:seed`. Os dois cursos só entram se não houver nenhum: o que foi editado pela Gestão fica como está.

O incidente mais novo sai na segunda-feira da semana em que o seed roda, e as conversas, nas duas semanas anteriores. Rodar de novo não move as datas. Para uma demonstração com o incidente desta semana, recrie o banco com `bin/setup --reset`, que **apaga os dados locais**.

O app abre em <http://localhost:3000>. Nas próximas vezes, `docker compose up -d` e `bin/dev` bastam.

## Verificar

```bash
bin/ci
```

Roda estilo, segurança, as fronteiras entre os módulos e os testes. É o mesmo comando do GitHub Actions. Só os testes: `bin/test-packs`.

## Redefinir uma senha

Ainda não há recuperação por e-mail. O responsável pelo app troca a senha por uma provisória, mostrada uma só vez, e as sessões da conta são encerradas:

```bash
bin/rails identity:reset_password EMAIL=ana@exemplo.com
```

## Dar o papel de admin

O admin cria cursos, escolhe quem ensina e acessa todos eles. Nenhuma tela dá esse papel:

```bash
bin/rails runner 'Identity::User.find_by!(email: "ana@exemplo.com").update!(role: "admin")'
```

Para tirar, o mesmo comando com `"member"`. Vale a partir do próximo pedido da pessoa.

## Produção

Ainda não há deploy. Os segredos vêm só do ambiente: `SECRET_KEY_BASE` e `DATABASE_URL`.

## Documentos

- [ROADMAP.md](ROADMAP.md): escopo, marcos, arquitetura e decisões
- [docs/fluxos](docs/fluxos/README.md): comportamento, permissões e casos de borda
- [DESIGN.md](DESIGN.md): cores, tipografia e formas

As fontes Geist e Geist Mono são distribuídas sob a [SIL Open Font License](public/fonts/OFL.txt).
