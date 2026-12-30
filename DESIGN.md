# Guia visual

Referência: https://expert.techleads.club, medida em 2026-12-23 no CSS e nos estilos calculados pelo navegador.

- **Medido** é o que existe no site.
- **Proposta** é a adaptação para esta POC. O site é uma página de venda; aqui é um produto de uso diário, então nem tudo se transporta igual.

**Em uma frase:** editorial e técnico, com fundo quase preto, papel quente, dourado para agir, cantos retos, linhas finas e rótulos em fonte mono.

## Cores

### Medido

| Token | Hex | Uso no site |
|---|---|---|
| `ink` | `#0F1114` | Fundo principal escuro; texto sobre claro |
| `ink-2` | `#14171B` | Superfície escura |
| `ink-3` | `#171A1F` | Seção escura alternada |
| `line-dark` | `#2A2E35` | Bordas sobre escuro (a mais usada) |
| `line-dark-soft` | `#22262C` | Divisórias discretas sobre escuro |
| `paper` | `#F3F1EB` | Fundo claro; texto principal sobre escuro |
| `line-light` | `#D9D5CA` | Bordas sobre claro |
| `mist` | `#A3A8B1` | Texto secundário sobre escuro |
| `mist-2` | `#7D828B` | Texto auxiliar sobre escuro |
| `slate` | `#5A5F68` | Texto secundário sobre claro |
| `gold` | `#C2A060` | Botão principal e destaque sobre escuro |
| `gold-dark` | `#8A6A2E` | Rótulos dourados sobre claro |
| `blue` | `#2747D6` | Blocos cheios e botão secundário |
| `blue-light` | `#5A72E3` | Linhas e detalhes sobre o azul e o escuro |
| `blue-mist` | `#E6E9FB` | Texto secundário sobre azul |
| `red` | `#E5181E` | Uma única seção de urgência |

O mapa de contribuições tem uma escala própria, de cinco tons. Não vêm do site: são o dourado misturado ao fundo, e só valem nele.

| Token | Hex | Contribuições no dia |
|---|---|---|
| `map-0` | `#1D2127` | Nenhuma |
| `map-1` | `#4A4029` | 1 |
| `map-2` | `#745F3B` | 2 ou 3 |
| `map-3` | `#9C814E` | 4 |
| `map-4` | `#D9B876` | 5 ou mais |

Seleção de texto: `ink` sobre `gold`.

### Proposta de papéis

| Papel | Cor | Exemplo |
|---|---|---|
| Ação principal | `gold` | "Continuar aula", no máximo uma por tela |
| Estrutura e seleção | `blue` | Aula atual, aba ativa, resposta aceita, a opção que a pessoa escolheu |
| Progresso | `gold` | Barra do curso |
| Erro | `error` | Validação de formulário |

- **Tema:** escuro em todo o app, porque a tela principal é um vídeo. `paper` aparece em blocos de destaque, não como segundo tema.
- **Vermelho:** só para erro. No site ele é urgência de venda, o que não existe aqui.
- **Erro sobre escuro:** `#FF3B40`, que o site usa em um detalhe, porque `red` tem contraste baixo para texto pequeno.

### Contraste

Mínimo WCAG AA para texto normal: 4,5.

| Texto sobre fundo | Razão | Texto pequeno |
|---|---|---|
| `paper` sobre `ink` | 16,7 | Sim |
| `mist` sobre `ink` | 7,9 | Sim |
| `gold` sobre `ink`, e o inverso | 7,7 | Sim |
| `paper` sobre `blue` | 6,3 | Sim |
| `slate` sobre `paper` | 5,7 | Sim |
| `#FF3B40` sobre `ink` | 5,4 | Sim |
| `mist-2` sobre `ink` | 4,9 | Sim |
| `blue-light` sobre `ink` | 4,46 | Não, por pouco |
| `gold-dark` sobre `paper` | 4,45 | Não, por pouco |
| `red` sobre `ink` | 4,0 | Não |
| `blue` sobre `ink` | 2,7 | Não; use só como fundo |
| `gold` sobre `paper` | 2,2 | Não; use `gold-dark` em texto grande |

## Tipografia

Duas famílias, ambas gratuitas e com licença SIL Open Font License: **Geist** para texto e títulos, **Geist Mono** para rótulos, números e metadados. Pesos carregados no site: Geist 300, 400, 500 e 600; Geist Mono 400 e 500.

### Medido

| Estilo | Tamanho | Peso | Altura de linha | Espaço entre letras |
|---|---|---|---|---|
| Título da página | até 68px | 600 | 1,02 | -0,045em |
| Título de seção | `clamp(34px, 4.2vw, 56px)` | 600 | 1,04 | -0,035em |
| Subtítulo grande | `clamp(28px, 3vw, 40px)` | 600 | 1,05 | -0,03em |
| Título de cartão | 21px | 600 | 1,2 | -0,02em |
| Texto de abertura | 17px | 400 | 1,6 | 0 |
| Texto | 15 a 16px | 400 | 1,6 a 1,65 | 0 |
| Texto menor | 14px | 400 | 1,55 | 0 |
| Botão | 14px | 600 | - | 0 |
| Rótulo (mono, maiúsculas) | 11px | 400 | - | 0,14em |
| Etiqueta (mono, maiúsculas) | 11px | 400 | - | 0,06 a 0,10em |

O padrão a guardar: quanto maior o título, mais apertadas as letras; quanto menor o rótulo mono, mais abertas.

### Proposta

- Título de página em 32 a 40px. Os 68px do site são para vender, não para usar todo dia.
- Rótulos mono em 12px no mínimo, e só para metadados curtos: `AULA 03`, `12:34`, `7 PISTAS`, `2 DE 8 AULAS`.
- Perguntas e respostas em 16px, com no máximo 72 caracteres por linha.

## Formas

### Medido

- **Cantos retos em tudo:** botões, cartões, etiquetas e blocos têm raio 0. As exceções são círculos (números em destaque, pontos de status) e o contador regressivo, com raio de 5 a 8px.
- **Linhas no lugar de sombras:** bordas de 1px separam o conteúdo, e os cartões não têm sombra.
- **Grades coladas:** os cartões dividem a mesma linha de 1px, como uma tabela.
- **Blocos de cor cheia:** um cartão azul ou dourado marca o destaque.
- **Números como elemento gráfico:** `01`, `02`, `03` em mono, dentro de quadrados pretos de cerca de 50px, ligados por uma linha.
- **Ícones mínimos:** `→` nos botões, `+` nas listas e perguntas.

### Medidas

| Item | Valor |
|---|---|
| Altura de botão | 40, 48, 52 ou 56px |
| Espaço lateral do botão | 18 ou 24px |
| Espaço interno do cartão | 28px 24px |
| Espaço interno da etiqueta | 6px 10px ou 8px 10px |
| Espaços mais usados | 8, 12, 16, 20, 24px |
| Largura máxima | 1280px |
| Margem lateral | `clamp(20px, 4vw, 48px)` |
| Espaço entre seções | `clamp(72px, 8vw, 112px)` |

### Movimento

- Transições de 0,35s com `cubic-bezier(.2, .7, .2, 1)`.
- O CSS do site respeita `prefers-reduced-motion`. Faremos o mesmo.

### Proposta

- Espaço entre seções de 32 a 48px, por ser um app e não uma página de venda.
- Em grades coladas, ponha a borda nos cartões, não no fundo da grade. No site, uma linha incompleta deixa um bloco cinza vazio.
- Foco do teclado sempre visível: contorno de 2px em `gold` sobre escuro e em `blue` sobre claro.

## Aplicação nas telas

| Tela | Como usar |
|---|---|
| Menu | Links na barra, a partir de 800px. Abaixo disso, só as iniciais da pessoa e o botão "Menu", os dois com 44px de altura. "Menu" abre um painel `ink-2` logo abaixo da barra |
| Cursos | O curso em destaque num bloco com linha: à esquerda, o título em 40px (28px em tela estreita), o lugar da aula no curso e o único botão `gold`; à direita, a capa. Abaixo, os outros em cartões separados por 16px, com a capa em cima, o título, quem ensina, com as iniciais em mono num quadrado de 32px, e, no canto, quantas aulas há, o progresso ou "Concluído". Um cartão sozinho fica deitado. Em tela estreita, a capa do destaque também vem em cima |
| Capa de curso | Um desenho por assunto, e um neutro para curso sem assunto: linhas em `mist-2` sobre `ink-3`, com um só detalhe em `gold`, que é a ideia do assunto (a busca no índice, o teste que falhou). Sem foto, logotipo ou outra cor |
| Gestão de cursos | Cartões em grade colada, com o estado em rótulo mono acima do título e, no fim, o link para o fórum com quantas perguntas esperam resposta. "Criar curso" é o único `gold`, e só o admin o vê |
| Editor do curso | Um módulo por bloco com linha, com as aulas numeradas em mono, como o aluno as vê. O formulário abre sobre `ink-2`, no lugar do botão que o abriu, e os botões dele são secundários. O tipo da aula escolhido fica em bloco `blue`. A prévia do vídeo tem até 560px de largura. "Publicar" ou "Publicar de novo" é o único `gold`; "Arquivar curso", "Voltar para rascunho" e "Apagar rascunho" são links em texto; uma confirmação abre no mesmo lugar, sobre `ink-2`. "Editar" e "Remover" são links em `mist` abaixo de cada título. As aulas arquivadas ficam no fim do módulo, sob o rótulo mono `ARQUIVADAS`, com o título em `mist`, sem número, e "Restaurar". A alça de arrastar (`⋮⋮`, em `mist-2`, com 44px), "Subir" e "Descer" ficam à direita do título ou, em tela estreita, abaixo dele. Uma linha de 2px em `blue-light` mostra onde o item arrastado vai ficar |
| Escolher instrutores | Pessoas em linhas de 1px, com o que fazem em `mist`; "Escolher" e "Tirar" são links em texto. No editor, a equipe abre sobre `ink-2`, com "Adicionar" e "Retirar", que valem na hora |
| Lista de aulas | Linhas de 1px, número em mono; a aula atual em bloco `blue` |
| Aula | Vídeo sobre `ink`; discussão abaixo dele, separada por linha, e lista de aulas ao lado. Em tela estreita, a lista vem depois da discussão. O único `gold` é o de concluir a aula. Ao lado dele, "Perguntar sobre 6:34", secundário e com a mesma altura; em tela estreita, os dois ocupam a largura toda. O que fica abaixo do vídeo tem a largura dele; o texto corrido, até 72 caracteres por linha |
| Aulas escondidas | A partir de 1000px, "Esconder aulas" em texto, à direita da linha do crédito. Sem a lista, o vídeo vai até a largura da página, 1184px, limitado pela altura da janela, e o título passa para baixo dele. O que fica abaixo tem a mesma largura do vídeo, que não fica pequeno ao rolar a página |
| Volta à pergunta | Depois que um minuto leva a página até o vídeo, "Voltar à pergunta" logo abaixo dele, na largura toda, com 48px, sobre `ink-2` e com borda `mist-2` |
| Vídeo pequeno | Com a lista de aulas à vista, a partir de 1000px de largura e 640px de altura, quando restam menos de 120px do vídeo grande na tela, o mesmo player passa para o alto da coluna da direita, com 316x200px, no lugar da lista de aulas. Abaixo dele, o título em 14px, os avisos do player e "Voltar ao vídeo grande" em texto |
| Discussão da aula | O título com o total de perguntas em rótulo mono ao lado, e "Fazer uma pergunta", secundário, à direita; em tela estreita, abaixo, na largura toda. O formulário abre sobre `ink-2` acima da lista, no lugar do botão, com "Perguntar" secundário e "Cancelar" em texto. Em tela estreita, os botões da discussão têm 48px, e os em texto, 44px |
| Minuto do vídeo | Etiqueta mono com borda `gold`: `12:34`. Em uma lista, fica logo depois do título da aula. Se é de um vídeo que a aula não tem mais, a borda é `mist-2`, com "do vídeo anterior" ao lado, em `mist` |
| Resposta aceita | Etiqueta `blue` com texto `paper` |
| Selo Instrutor | Etiqueta mono com borda `mist-2`, ao lado do nome, só nas perguntas de aula |
| Início | A saudação com o primeiro nome e, abaixo, a data em `mist`. Dois blocos colados, 8 para 5: à esquerda, o da ação principal em `gold`, com o título em 40px (28px em tela estreita) e o botão em `ink`; à direita, com linha. Em tela estreita, um sobre o outro, com cada título em até 2 linhas e, nas telas com até 700px de altura, a saudação em 28px e em uma linha, e os blocos com 16px acima, abaixo e entre as partes. O aviso do primeiro acesso é uma linha de texto, sem `gold` |
| A causa real saiu, no Início | Logo depois dos dois blocos, na largura toda, sobre `ink-2` com linha: o rótulo mono, o título do incidente em 21px e "Ver a causa real", secundário, à direita; em tela estreita, abaixo |
| Lugar da aula no curso | Um segmento de 6px por aula, com 4px entre eles: cheio nas concluídas, contornado na atual. Com mais de 12 aulas, uma barra contínua. Em `gold` sobre `ink` ou em `ink` sobre `gold`; os que faltam, em `line-dark` ou no próprio `gold` com 30% de `ink` |
| Mapa de contribuições | Entre os dois blocos e as conversas. Um quadradinho reto por dia, na escala `map-0` a `map-4`, em colunas de segunda a domingo; em tela estreita, 20px com 4px de espaço, e a rolagem lateral é só dele. O dia aberto tem contorno `paper`; o foco, `gold`, como no resto do app. O popover tem 320px, fundo `ink-2` e linha `mist-2`, 8px abaixo do dia e sem sair do mapa na horizontal: a data, cada tipo em `paper` e os itens como links em `mist` |
| Conversas no Início | Depois dos blocos, em colunas coladas com linha de 1px, sem `gold`: o motivo em `mist`, o começo do texto em até 2 linhas e, em mono, a origem e quantas respostas há |
| Pessoa em uma conversa | Quadrado com as iniciais em mono e borda de 1px, nome em destaque e o que ela faz em `mist`. No post, o quadrado tem 40px, e o que ela faz fica abaixo do nome; em uma resposta, 32px, e tudo em uma linha |
| Conversa aberta | Só ela na página, na largura toda, até 1184px, com o link de volta para a lista no topo. O texto corrido tem até 72 caracteres por linha; o código usa a largura toda. O post fica em um bloco `ink-2` com linha, com o texto em 22px (19px em tela estreita) e, abaixo dele, o assunto ou a aula. Depois vem o campo de resposta, que começa com 2 linhas e cresce, com "Responder" à direita da dica; em tela estreita, abaixo dela. As respostas vêm por último, direto sobre o fundo da página, separadas por linhas de 1px e com o texto recuado para depois das iniciais. |
| Pergunta aberta na aula | No espaço da discussão, sem bloco: "Pergunta" com o minuto ao lado, o texto em 16px direto sobre o fundo, as respostas separadas por linhas de 1px, sem recuo e com as iniciais em 40px, e o campo por último, com 4 linhas. O código fica sobre `ink-2` |
| Comunidade e fórum do curso | A lista ocupa a página, e a conversa abre em outra. Na página Comunidade, "Começar uma conversa" é o único botão `gold` e fica no canto superior direito; em tela estreita, abaixo do texto de abertura |
| Filtros da lista | Uma linha de opções com borda de 1px; as escolhidas em bloco `blue`. "Sem resposta" fica separado dos assuntos |
| Editar e apagar | Links em `mist` abaixo do próprio texto. A marca "Editada" vem ao lado da data. A confirmação mostra o texto sobre `ink-2`, com "Apagar de vez" em `gold` |
| Sessão encerrada em uma conversa | Aviso com borda `error` sobre `ink`, preso ao pé da tela enquanto a conversa está à vista. Na aula, passa para o alto da tela quando encostaria no vídeo |
| Texto de uma conversa | Geist 16px em `paper`, menos o do post. Código em Geist Mono sobre `ink` ou, em uma resposta, sobre `ink-2`, com borda e rolagem própria no bloco; citação em `mist` com uma linha à esquerda |
| Texto de uma aula | Como o de uma conversa, com o código sobre `ink-2`, porque a página já é `ink` |
| Fórum na página do curso | Duas conversas em cartões com linha; "Ninguém respondeu ainda" em `gold`. Em Cursos, só um link em texto |
| Primeiro acesso | Uma etapa por tela, com barra de progresso; ao lado, cartão `paper` que mostra como a comunidade vai ver a pessoa. "Preencher depois" sempre visível. As opções marcadas ficam em bloco `blue`, e a linha da grade continua entre elas |
| Incidente: pistas | Grade colada, com tipo em rótulo mono e título; aberta, o conteúdo aparece em Geist Mono sobre `ink-2`, com rolagem própria. A que ainda não saiu tem só o dia, em `mist` |
| Incidente: diagnóstico | Causas em linhas de 1px; a marcada em bloco `blue`. Na semana, abaixo delas, o palpite da pessoa em `paper` e o dia em que a causa sai, em `mist`. "Dar palpite", "Trocar palpite" ou, depois da semana, "Dar o diagnóstico" é o único botão `gold` |
| Incidente: quadro de evidências | As causas são títulos em `paper`, com as evidências de cada uma em linhas coladas de 1px: "Aponta para" com contorno contínuo, "Descarta" com contorno tracejado, a pista em rótulo mono e a frase em `paper`. A diferença está no texto e na linha, nunca em cor de certo ou errado. O formulário fica à direita, sobre `ink-2`, com "Publicar evidência" secundário; em tela estreita, vem antes das causas. No resultado, só leitura, com a etiqueta "Causa real". "Editar" e "Apagar", em texto, só na evidência da própria pessoa |
| Incidente: resultado | Causa real em bloco `paper`; a escolha da pessoa com etiqueta `blue`, certa ou não |
| Divisão das escolhas | Barras horizontais retas, com a contagem em mono: `3 DE 8`; `blue` na opção da pessoa, `mist-2` nas outras. Se só ela respondeu, as opções sem barras |
| Decisão no vídeo | Bloco com linha de 1px logo abaixo do vídeo pausado, que continua à vista: nada pode ficar sobre o player. O minuto em rótulo mono, a pergunta e as opções em linhas de 1px; "Pular" e "Continuar" têm o mesmo tamanho das opções. Sem `gold` nas opções, que é de concluir a aula. Com o vídeo pequeno, a decisão fica na lista, com "Pular" ou "Continuar", e um aviso abaixo dele leva até ela. A lista "Decisões da aula" fica entre o botão de concluir e a discussão, separada por linha, com o minuto na etiqueta dele. No editor, as decisões abrem sobre `ink-2`, abaixo da aula |
| Desafio | Restrição em etiqueta mono com borda `gold`: `SEM REDIS`; a solução da pessoa e a outra em duas colunas, empilhadas em tela estreita |

**Tom do incidente, da decisão e do desafio:** ferramenta de trabalho, não jogo. Sem confete, medalha, contador de sequência ou mascote, e sem `error` para um diagnóstico diferente da causa real.

## Tokens

Fonte única dos valores no código. Copiar para o CSS do app no M0.

```css
:root {
  --ink: #0f1114;
  --ink-2: #14171b;
  --ink-3: #171a1f;
  --line-dark: #2a2e35;
  --line-dark-soft: #22262c;
  --paper: #f3f1eb;
  --line-light: #d9d5ca;
  --mist: #a3a8b1;
  --mist-2: #7d828b;
  --slate: #5a5f68;
  --gold: #c2a060;
  --gold-dark: #8a6a2e;
  --blue: #2747d6;
  --blue-light: #5a72e3;
  --blue-mist: #e6e9fb;
  --red: #e5181e;
  --error: #ff3b40;
  --map-0: #1d2127;
  --map-1: #4a4029;
  --map-2: #745f3b;
  --map-3: #9c814e;
  --map-4: #d9b876;

  --font-sans: "Geist", system-ui, sans-serif;
  --font-mono: "Geist Mono", ui-monospace, monospace;

  --radius: 0;
  --border-dark: 1px solid var(--line-dark);
  --border-light: 1px solid var(--line-light);

  --page-max: 1280px;
  --page-gutter: clamp(20px, 4vw, 48px);

  --ease: cubic-bezier(.2, .7, .2, 1);
  --duration: .35s;
}
```

## O que não copiar

- Logotipo, nome, fotos, textos e depoimentos do site.
- Elementos de venda: contagem de vagas, faixa vermelha, botão fixo no rodapé.

Se o projeto ficar público, incluir no README que é um estudo independente, sem vínculo com a marca de referência.
