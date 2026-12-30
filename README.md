# Community POC

Plataforma de comunidade e cursos para devs sêniores, feita para aprender Rails, Hotwire e PostgreSQL construindo algo real.

**O problema:** um dev sênior tem pouco tempo e muita coisa disputando a atenção dele. Mais um feed infinito não ajuda.

**A hipótese:** ele volta toda semana se a plataforma o chamar por algo que valha a pena e caiba no tempo que tem.

## O que dá para fazer

- **Incidente da semana:** investigar um caso de produção com uma pista nova por dia, de segunda a sexta, dar um palpite, ler e escrever o que cada pista mostra, mudar de ideia até domingo e, na segunda-feira, ver a causa real e o que os outros escolheram.
- **Cursos:** assistir às aulas, retomar o vídeo do ponto em que parou e tomar decisões no meio dele.
- **Comunidade:** perguntar em um minuto exato da aula ou conversar no espaço geral, com respostas em tempo real.
- **Início:** continuar de onde parou e rever o que fez em cada dia dos últimos 12 meses.
- **Gestão de cursos:** criar, montar e publicar um curso pela tela.

## Como é feito

Ruby 4.0, Rails 8.1, Hotwire e PostgreSQL, em um monólito modular: um app e um banco, com o código dividido em `packs/`. Cada módulo só usa os que estão abaixo dele no diagrama, e só pela API pública. O CI falha quando um usa o código de outro fora dessa regra.

```mermaid
flowchart TD
    Community --> Learning
    Practice --> Learning
    Learning --> Identity
    Identity --> Platform
```

| Módulo | Responsabilidade |
|---|---|
| `Community` | Perguntas, respostas, espaço geral e fórum de cada curso |
| `Practice` | Incidente da semana |
| `Learning` | Cursos, aulas, decisões no vídeo e progresso |
| `Identity` | Conta, sessão, papel e interesses |
| `Platform` | Classes base e componentes visuais, sem regra de negócio |

Três escolhas que definem o projeto:

- **Módulos em uma POC:** é mais estrutura do que o tamanho pede. O objetivo é aprender o padrão.
- **Sem pontos, ranking ou sequência de dias:** premiam presença e tempo livre. O que traz a pessoa de volta é o próprio problema.
- **Falha isolada:** se a comunidade ou o incidente falhar, as aulas continuam funcionando.

Pagamento, chat, app mobile e hospedagem própria de vídeo ficaram [fora do escopo](ROADMAP.md#fora-do-escopo). As outras escolhas, com os motivos, estão em [Decisões](ROADMAP.md#decisões).

## Rodar na sua máquina

Você precisa do Docker e do [Mise](https://mise.jdx.dev), [ativado no terminal](https://mise.jdx.dev/getting-started.html). Ainda não há versão publicada.

```bash
mise install          # Ruby
docker compose up -d  # PostgreSQL, na porta 5434
bin/setup             # gems, banco com dados de demonstração e servidor
```

Abra <http://localhost:3000> e crie uma conta. Para ver a Gestão de cursos, dê a ela o [papel de admin](docs/fluxos/admin.md#dar-o-papel-de-admin).

Nas próximas vezes, `docker compose up -d` e `bin/dev` bastam. `bin/setup --reset` recria o banco com o incidente na semana atual e **apaga os dados locais**.

Antes de enviar uma mudança, rode `bin/ci`, o mesmo comando do GitHub Actions: estilo, segurança, fronteiras entre os módulos e testes. Só os testes: `bin/test-packs`.

## Documentos

- [ROADMAP.md](ROADMAP.md): escopo, marcos, arquitetura e decisões
- [docs/fluxos](docs/fluxos/README.md): comportamento, permissões e casos de borda
- [DESIGN.md](DESIGN.md): cores, tipografia e formas

---

Estudo independente, sem vínculo com a marca de referência visual citada no [DESIGN.md](DESIGN.md). As fontes Geist e Geist Mono são distribuídas sob a [SIL Open Font License](public/fonts/OFL.txt).
