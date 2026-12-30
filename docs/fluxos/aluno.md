# Fluxos do aluno

[Voltar ao mapa geral](README.md)

## 1. Entrar na plataforma (M0)

```mermaid
flowchart TD
    A(["Abre a plataforma"]) --> B{"Tem conta?"}
    B -->|"não"| C["Cadastro: nome, e-mail e senha"]
    C --> D{"Dados válidos?"}
    D -->|"não"| E["Mostra o erro no campo"] --> C
    D -->|"sim"| PA["Primeiro acesso, que dá para adiar (M2)"] --> OK

    B -->|"sim"| F["Login"]
    F --> G{"E-mail e senha corretos?"}
    G -->|"sim"| OK
    G -->|"não"| H["E-mail ou senha incorretos"] --> F

    OK{"Tentava abrir uma aula?"}
    OK -->|"sim"| M(["Volta para a aula"])
    OK -->|"não"| N(["Início"])

    classDef tela fill:#f3f1eb,stroke:#0f1114,color:#0f1114
    classDef fim fill:#c2a060,stroke:#0f1114,color:#0f1114
    classDef erro fill:#b80f14,stroke:#b80f14,color:#f3f1eb
    class C,F,PA tela
    class M,N fim
    class E,H erro
```

A mensagem de login não diz qual dos dois campos está errado. Assim ninguém descobre por ali quem tem conta.

Não há recuperação de senha por e-mail por enquanto. Quem esquece a senha pede ao responsável pelo app, que a troca por uma provisória, mostrada uma só vez. As sessões da conta são encerradas:

```bash
bin/rails identity:reset_password EMAIL=ana@exemplo.com
```

### Primeiro acesso (M2)

Vem logo depois do cadastro. Serve para a comunidade conhecer a pessoa e para o Início já começar com algo do interesse dela. Tudo é opcional.

```mermaid
flowchart TD
    A(["Acabou de criar a conta"]) --> B["1. O que faz e em que trabalha agora"]
    B -->|"continuar"| C["2. O que quer aprender e em que pode ajudar"]
    C -->|"continuar"| D["3. Quanto tempo tem por semana"]
    D -->|"concluir"| E["Salva as respostas"]
    B -->|"preencher depois"| F["Salva o que já foi escrito"]
    C -->|"preencher depois"| F
    D -->|"preencher depois"| F
    E --> G(["Início"])
    F --> H(["Início, com o aviso para completar"])
    H -->|"completar"| I["Volta à primeira etapa sem resposta"]
    H -->|"agora não"| J(["O aviso não aparece mais"])

    classDef tela fill:#f3f1eb,stroke:#0f1114,color:#0f1114
    classDef sistema fill:#2747d6,stroke:#2747d6,color:#f3f1eb
    classDef fim fill:#c2a060,stroke:#0f1114,color:#0f1114
    class B,C,D,I tela
    class E,F sistema
    class G,H,J fim
```

| Resposta | Quem vê | Para que serve |
|---|---|---|
| O que faz, em até 60 caracteres | Todos os membros | Aparece junto do nome nas perguntas e respostas |
| Em que trabalha agora, em até 140 caracteres | Todos os membros | Mostra de onde a pessoa fala |
| O que quer aprender e em que pode ajudar, por assunto | Todos os membros | Sugerir cursos e escolher conversas |
| Tempo por semana: menos de 1 hora, de 1 a 3, mais de 3 ou "Prefiro não dizer" | Só a própria pessoa | Escolher a ação principal do Início |

- **Etapa em branco:** dá para continuar sem responder.
- **Mudar depois:** a pessoa abre as mesmas etapas pelo próprio nome no menu, mesmo se dispensou o aviso. Em tela estreita, o menu mostra as iniciais.
- **Aviso no Início:** aparece enquanto alguma etapa estiver sem resposta, também para contas criadas antes do primeiro acesso. "Agora não" e "Concluir" o encerram de vez, mesmo com etapas em branco. Uma etapa com só um dos campos preenchido conta como respondida.
- **Quem veio de uma aula:** passa pelo primeiro acesso e depois volta para a aula. Vale para qualquer página que a pessoa tentava abrir, uma só vez, e sair da conta a esquece.
- **"Preencher depois":** grava o que está na tela, como "Continuar". Só muda para onde a pessoa vai.
- **Texto acima do limite:** a etapa mostra o erro no campo, com o texto ainda nele, e não grava nada.
- **Cartão ao lado da etapa:** mostra como a comunidade vai ver a pessoa e acompanha o que ela digita. Sem JavaScript, mostra o que está gravado.

## 2. Início (M2)

```mermaid
flowchart TD
    A(["Abre o Início"]) --> B{"Tem curso em andamento?"}
    B -->|"sim"| C["Continuar: próxima aula e minuto"]
    B -->|"não"| D["Sugere cursos do catálogo"]

    A --> E{"Há conversas nos cursos da pessoa ou no espaço geral? (M3)"}
    E -->|"sim"| F["Até 3, com o motivo de cada uma"]
    E -->|"não"| Y["O bloco não aparece"]

    A --> K{"Há incidente para mostrar?"}
    K -->|"sim"| S["Incidente e em que ponto a pessoa está"]
    K -->|"não"| U["O bloco não aparece"]

    C --> L(["Aula"])
    D --> M(["Página do curso"])
    F --> N(["Conversa"])
    S --> O(["Incidente"])

    classDef tela fill:#f3f1eb,stroke:#0f1114,color:#0f1114
    classDef fim fill:#c2a060,stroke:#0f1114,color:#0f1114
    class C,D,F,S,U,Y tela
    class L,M,N,O fim
```

A tela começa com "Olá novamente, " e o primeiro nome da pessoa, ou só "Olá, " para quem não tem curso em andamento nem contribuições, e a data de hoje. Depois vêm dois blocos, continuar e incidente, o aviso de que a causa de um incidente saiu, se houver, e uma linha com o aviso do primeiro acesso para quem não terminou. O mapa das contribuições e as conversas vêm depois: em tela estreita, ao rolar.

As conversas são escolhidas nesta ordem, até completar três:

1. alguém respondeu à pergunta da pessoa;
2. é da aula que ela está fazendo;
3. é de um assunto em que ela disse que pode ajudar;
4. é de um assunto que ela quer aprender;
5. ninguém respondeu ainda;
6. as mais recentes do espaço geral.

Dentro de cada motivo, vem primeiro a da atividade mais recente. Uma conversa aparece uma vez só, com o primeiro motivo que serve.

- **De onde vêm:** do espaço geral e dos cursos a que a pessoa tem acesso. Os motivos por assunto valem só para o espaço geral.
- **"Alguém respondeu":** a última resposta é de outra pessoa. Sai quando ela aceita uma resposta, responde de volta ou passam 14 dias.
- **O que fica de fora:** nos outros motivos, as conversas que a pessoa começou e as que já respondeu. Em "pode ajudar", também as resolvidas.
- **Nenhuma conversa, ou a comunidade fora do ar:** o bloco não aparece.

Para quem disse ter menos de 1 hora por semana, o incidente é a ação principal: vem em primeiro lugar, mesmo com um curso em andamento, até a pessoa dar o palpite. Os cursos sugeridos começam pelos assuntos que a pessoa quer aprender e, dentro de cada grupo, seguem a ordem do catálogo; um curso sem assunto vem depois. Sem essas respostas, vale a ordem padrão.

O incidente mostrado é o desta semana, mesmo que a pessoa já tenha dado o palpite. Se a semana não tiver um, é o mais recente em que ela ainda não respondeu, identificado como de outra semana.

- **Continuar:** com vários cursos em andamento, aparece só o de atividade mais recente, seja matrícula, posição salva ou aula concluída. O minuto aparece quando há um salvo. "Aula 2 de 4" é o lugar da aula entre as ativas do curso, com um segmento por aula ou, com mais de 12, uma barra só.
- **Incidente:** durante a semana dele, diz quantas pistas já saíram, quantas a pessoa abriu e o dia da próxima ou, com o palpite dado, que dá para trocá-lo até domingo. Nada diz que ela perdeu um dia. No de outra semana, diz quantas ela abriu e se falta o diagnóstico.
- **A causa real saiu:** a partir da segunda-feira seguinte, quem deu palpite vê o título do incidente e "Ver a causa real", junto do incidente novo ou sem ele. O aviso não diz a causa e fica, sem prazo, até a pessoa abrir o resultado. Com dois por ver, aparece só o mais recente. Quem só abriu pistas, ou deu o diagnóstico depois da semana, não o recebe. Se a consulta falhar, o Início aparece sem ele.
- **Conversas:** cada uma mostra quantas respostas tem.

### Mapa de contribuições

Um quadradinho por dia, da segunda-feira de 52 semanas atrás até hoje, em colunas de segunda a domingo, com o total do período. O tom vem do número do dia: nenhuma, 1, 2 ou 3, 4, 5 ou mais. É só da própria pessoa e mostra o que ela já fez: não há sequência, meta, pontos nem comparação.

| Conta | Em que dia | Quantas vezes |
|---|---|---|
| Aula concluída | O da primeira conclusão | Uma, mesmo que a pessoa a conclua de novo |
| Decisão no vídeo respondida | O da resposta | Uma por decisão. Pular não conta |
| Conversa ou pergunta de aula aberta | O em que foi aberta | Uma. Editar o texto ou aceitar uma resposta não conta |
| Dúvida respondida: a conversa de outra pessoa | O da resposta | Uma por conversa e por dia. Responder na própria conversa não conta |
| Incidente | O em que a pessoa abriu uma pista, publicou uma evidência, deu o primeiro palpite ou o diagnóstico | Uma por incidente e por dia. No dia do primeiro palpite ou do diagnóstico, aparece como diagnosticado, e não como investigado. Só trocar o palpite não conta |

Assistir a uma parte de uma aula não conta, e o app não guarda em que dias isso aconteceu.

Ao clicar em um dia, um popover mostra a data e os itens daquele dia, agrupados por tipo, cada um com o link para voltar a ele. Com mais de 3 itens de um tipo, aparecem 3 e "Mostrar mais N".

- **Fechar:** clicar de novo no mesmo dia, clicar fora, "Fechar" ou Esc. Nos dois últimos, o foco volta ao quadradinho. Clicar em outro dia o mostra direto.
- **Teclado:** o Tab para em um só quadradinho, o de hoje. As setas para cima e para baixo levam ao dia anterior e ao seguinte, e as para os lados, à semana anterior e à seguinte. Enter abre o dia, e, com o popover aberto, ele acompanha as setas.
- **Sem ver as cores:** cada quadradinho diz a data e a contagem, para o leitor de tela e ao parar o mouse sobre ele: "Segunda-feira, 28 de dezembro: 5 contribuições".
- **Tela com menos de 800px:** o mapa abre nas semanas mais recentes, e só ele rola para o lado.
- **Sessão encerrada ao clicar em um dia:** a página de entrar e, depois dela, o Início.
- **Página aberta há tempo:** o dia é sempre lido de novo ao abrir. Se mudou, o quadradinho e o total se corrigem.
- **Aula arquivada depois:** o item e a contagem ficam, com "(aula arquivada)" e sem link.
- **Decisão arquivada, ou de um vídeo que a aula não tem mais:** o item fica só com o título da aula, sem o minuto.
- **Conversa ou resposta apagada:** sai da contagem e do popover, também para quem respondeu na conversa de outra pessoa.
- **Sem acesso ao curso de uma pergunta de aula:** a pergunta e as respostas da pessoa nela saem, até ela ter acesso de novo.
- **Incidente:** só o título e se a pessoa o investigou ou diagnosticou, nunca a causa real nem a que ela escolheu.
- **Um módulo fora do ar:** o mapa e o popover mostram o que os outros responderam e "Parte das suas contribuições não está disponível agora.", sem dizer que não há contribuições. O quadradinho só se corrige quando os três respondem.
- **Dia sem nada:** "Nenhuma contribuição neste dia."
- **Nenhuma contribuição no período:** acima do mapa, "Seu histórico começa aqui: cada aula, conversa e incidente marca o dia."
- **Falha ao abrir um dia:** "Não foi possível carregar este dia. Tente de novo."
- **Dia que ainda não chegou, ou que não existe:** 404.
- **No celular:** cada título ocupa até 2 linhas, para os botões dos dois blocos aparecerem sem rolar em 375x667. O leitor de tela lê o título inteiro.
- **Sugestões:** até 2 cursos, sem os que a pessoa já faz, concluiu ou ensina. Se não sobrar nenhum, aparece o link para o catálogo.
- **Destaque:** um só bloco dourado, sempre o primeiro: o de continuar. Sem curso em andamento, ou para quem tem menos de 1 hora, é o do incidente ainda sem palpite.

## 3. Escolher e começar um curso (M1)

```mermaid
flowchart TD
    A(["Catálogo"]) --> B{"Há cursos publicados?"}
    B -->|"não"| C["Aviso: nenhum curso ainda"]
    B -->|"sim"| P["Um curso em destaque e os outros em cartões"]
    P --> D["Página do curso: módulos e aulas"]
    P -->|"destaque em andamento: Continuar aula"| L
    D --> E{"Está logado?"}
    E -->|"não"| F["Login ou cadastro"] --> D
    E -->|"sim"| G{"Já é matriculado?"}
    G -->|"não"| N{"É instrutor do curso ou admin?"}
    N -->|"sim"| O["Botão Ver aulas, sem matrícula"] --> J
    N -->|"não"| H["Botão Começar curso"]
    H --> I["Cria a matrícula"] --> J(["Primeira aula"])
    G -->|"sim, em andamento"| K["Botão Continuar"] --> L(["Aula onde parou"])
    G -->|"sim, concluído"| M["Botão Rever"] --> J

    classDef tela fill:#f3f1eb,stroke:#0f1114,color:#0f1114
    classDef sistema fill:#2747d6,stroke:#2747d6,color:#f3f1eb
    classDef fim fill:#c2a060,stroke:#0f1114,color:#0f1114
    class C,D,F,H,K,M,O,P tela
    class I sistema
    class J,L fim
```

**O curso em destaque** é, nesta ordem:

1. o curso em andamento com a atividade mais recente, com a aula em que a pessoa parou e "Continuar aula";
2. o primeiro que o Início sugeriria, com "Ver curso": primeiro os assuntos que a pessoa quer aprender. Para um visitante, é o primeiro do catálogo;
3. nenhum, para quem já concluiu ou ensina todos.

- **Outros cursos:** ficam na ordem do catálogo. Cada um diz quantas aulas tem, quantas a pessoa já concluiu ou que ela terminou o curso.
- **Curso arquivado em andamento:** continua no Início, mas não aparece aqui, porque saiu do catálogo.
- **Capa:** vem do assunto do curso. Sem assunto, é uma neutra.

## 4. Fazer uma aula (M1)

```mermaid
flowchart TD
    A(["Abre a aula"]) --> P{"Tem acesso ao curso?"}
    P -->|"não"| Q(["Página do curso"])
    P -->|"sim"| B{"Tipo da aula"}

    B -->|"texto"| C["Lê o conteúdo"]
    B -->|"vídeo"| D{"O vídeo carrega?"}
    D -->|"não"| E["Link para ver no YouTube"]
    D -->|"sim"| F{"Já tinha começado?"}
    F -->|"sim"| G["Retoma do minuto salvo"]
    F -->|"não"| H["Começa do início"]
    G --> I["Assistindo"]
    H --> I
    I -->|"a cada 10 s ou ao pausar"| J["Salva a posição"] --> I
    I -->|"sai da página"| K(["Pode retomar depois"])
    I -->|"vídeo termina"| L

    C -->|"clica em concluir"| L
    E -->|"clica em concluir"| L
    I -->|"clica em concluir"| L

    L["Marca a aula como concluída"] --> M["Atualiza o progresso"]
    M --> N{"Era a última pendente?"}
    N -->|"não"| O(["Oferece a próxima aula"])
    N -->|"sim"| R(["Curso concluído"])

    classDef tela fill:#f3f1eb,stroke:#0f1114,color:#0f1114
    classDef sistema fill:#2747d6,stroke:#2747d6,color:#f3f1eb
    classDef fim fill:#c2a060,stroke:#0f1114,color:#0f1114
    classDef erro fill:#b80f14,stroke:#b80f14,color:#f3f1eb
    class C,G,H,I tela
    class J,L,M sistema
    class K,O,Q,R fim
    class E erro
```

Têm acesso os matriculados, os instrutores do curso e o admin. Para quem não é matriculado, posição e conclusão não são salvas.

No computador, quando a pessoa rola a página para além do vídeo, ele fica pequeno, no lugar da lista de aulas, e continua do mesmo ponto. "Voltar ao vídeo grande" leva até ele. Isso não acontece com as aulas escondidas, em uma janela baixa ou estreita demais, sem vídeo, em tela cheia, nem com o foco do teclado na lista de aulas.

Também no computador, "Esconder aulas" tira a lista de aulas e aumenta o vídeo, sem pará-lo. O que está abaixo dele passa a ter a mesma largura, e o vídeo não fica pequeno ao rolar a página. "Mostrar aulas" desfaz. A escolha fica neste navegador e vale para todos os cursos. Em uma aula de texto ou em tela estreita, a lista aparece sempre.

Se a aula tiver decisões, o vídeo pausa nelas, como mostra a [seção 8](#8-decida-antes-de-ver-m5).

## 5. Perguntar e receber ajuda (M3)

```mermaid
flowchart TD
    A(["Está na aula"]) --> B["Discussão da aula"]
    B --> C{"A dúvida já foi feita?"}
    C -->|"sim"| D["Abre a pergunta existente"]
    C -->|"não"| E["Escreve a pergunta"]
    E --> F{"Marcar o minuto?"}
    F -->|"sim"| G["Anexa a etiqueta 12:34"]
    F -->|"não"| H["Vale para a aula toda"]
    G --> I{"Texto preenchido?"}
    H --> I
    I -->|"não"| J["Mostra o erro"] --> E
    I -->|"sim"| K["Publica na aula e no fórum do curso"]
    K --> L["Respostas chegam em tempo real"]
    D --> L
    L --> M{"É o autor da pergunta?"}
    M -->|"não"| N(["Lê ou responde"])
    M -->|"sim"| O{"Alguma resolveu?"}
    O -->|"ainda não"| P(["Continua aberta para outras respostas"])
    O -->|"sim"| R["Marca como aceita"]
    R --> S(["Resposta em destaque"])

    classDef tela fill:#f3f1eb,stroke:#0f1114,color:#0f1114
    classDef sistema fill:#2747d6,stroke:#2747d6,color:#f3f1eb
    classDef fim fill:#c2a060,stroke:#0f1114,color:#0f1114
    classDef erro fill:#b80f14,stroke:#b80f14,color:#f3f1eb
    class B,D,E,G,H,R tela
    class K,L sistema
    class N,P,S fim
    class J erro
```

- **Quem participa:** quem tem acesso ao curso. Uma pergunta de aula não aparece para mais ninguém, nem no espaço geral.
- **Onde fica:** abaixo do vídeo. A pergunta abre no mesmo lugar da lista, e o vídeo continua. O campo de resposta vem depois das respostas. Uma resposta que chega não tira o campo do lugar de quem escreve.
- **Primeiro as perguntas:** a lista vem antes do formulário, com o total ao lado do título. "Fazer uma pergunta" abre o formulário acima da lista. O total muda junto com a lista e, com uma pergunta aberta, se acerta na volta.
- **Texto não publicado:** "Cancelar" fecha o formulário e guarda o texto e o minuto. Abrir uma pergunta também: na volta à lista, o formulário está como a pessoa o deixou. Recarregar ou sair da aula apaga o texto.
- **Tudo o mais é como no [espaço geral](#9-conversar-no-espaço-geral-m3):** texto, ordem, tempo real, resposta aceita, editar e apagar.
- **Marcar o minuto:** um botão pega o segundo em que o vídeo está, com "Tirar" para desfazer, no lugar do botão. O vídeo continua, e o minuto marcado não muda. Depois do fim, vale 2 segundos antes dele. Sem vídeo, o botão não aparece.
- **Perguntar a partir do vídeo:** "Perguntar sobre 6:34", junto de "Concluir aula", acompanha o vídeo e leva ao formulário aberto, com esse minuto marcado. Se havia um minuto, ele muda, e o texto fica. Com uma pergunta aberta, a lista volta. Sem vídeo ou sem a discussão, o botão não aparece.
- **Resposta ou edição não enviada:** "Perguntar sobre" não a apaga. A página vai até ela e pede para enviar ou apagar o texto antes.
- **Clicar em `12:34`:** o vídeo toca daquele ponto e fica à vista. Com o vídeo pequeno, a página não se move, e os avisos do player aparecem abaixo dele. Vale como avançar à mão: a posição passa a ser salva dali.
- **Voltar à pergunta:** se a página precisou rolar até o vídeo, um botão abaixo dele leva de volta à pergunta ou, se o minuto era da lista, à mesma pergunta nela. O botão some depois de usado, ou quando a pessoa abre outra coisa na discussão. O minuto de uma decisão não o oferece.
- **O vídeo pausa se for sair da tela:** com "Perguntar sobre" e "Voltar à pergunta", ele só continua se ficar pequeno ao lado. Pausado, não salva um ponto novo nem conclui a aula.
- **Voltar para onde estava:** abaixo do vídeo aparece "Você estava em 40:00", com "Voltar para lá", enquanto a página está aberta. Quem sai sem voltar retoma do trecho que viu. Um salto de menos de 30 segundos não mostra o atalho.
- **Vídeo que termina logo depois de um salto:** com menos de 1 minuto assistido, não conclui a aula nem volta a posição ao início. A conta continua se a pessoa sair e voltar à aula no mesmo navegador.
- **O navegador não deixou tocar:** depois de 3 segundos, a página pede um toque no vídeo, que abre no mesmo minuto.
- **Selo Instrutor:** aparece ao lado do nome de quem ensina naquele curso, na pergunta e na resposta. Quem deixa de ensinar perde o selo, e o texto fica.
- **Vídeo trocado depois da pergunta:** o minuto aparece com "do vídeo anterior", sem link. Se a página ainda toca o vídeo antigo, uma pergunta com minuto é recusada, e o texto fica: dá para tirar o minuto ou abrir a aula de novo.
- **Editar a pergunta:** muda só o texto. A aula e o minuto ficam, porque as respostas falam daquele trecho.
- **Texto apagado durante a edição:** o aviso aparece acima do campo, e o que a pessoa escreveu continua à vista. No espaço geral, também.
- **Publicar o mesmo texto de novo:** na mesma aula e no mesmo minuto do mesmo vídeo, abre a pergunta que já existe.
- **Sessão encerrada com a aula aberta:** o vídeo, a discussão e o texto ficam, com o aviso e o link para entrar em outra aba. O aviso nunca cobre o vídeo. Vale também ao concluir a aula.
- **Aula removida ou arquivada com a página aberta:** "Concluir aula" e "Perguntar" dizem que ela saiu do curso. A página e o texto ficam.
- **Acesso perdido com a discussão aberta:** o aviso entra no lugar das perguntas, sem o total. O texto do formulário fica à vista e, depois de fechado, "Fazer uma pergunta" não aparece mais.
- **Discussão fora do ar:** só o espaço dela mostra o aviso.

## 6. Ajudar outras pessoas (M3)

```mermaid
flowchart TD
    A(["Página do curso"]) --> V{"Tem acesso ao curso?"}
    V -->|"não"| W(["O fórum não aparece"])
    V -->|"sim"| X["Duas conversas do fórum"]
    X -->|"abrir o fórum"| Z["Fórum do curso"]
    X -->|"escolhe uma"| C
    Y(["Catálogo: pessoas esperando ajuda"]) --> Z
    Z --> B["Filtro: sem resposta"]
    B --> C["Abre uma pergunta"]
    C --> D{"Tem minuto marcado?"}
    D -->|"sim"| E["Clica em 12:34 e vê o trecho"]
    D -->|"não"| F["Lê a pergunta"]
    E --> G["Escreve a resposta"]
    F --> G
    G --> H["Aparece para quem está na página"]
    H --> I{"Foi aceita?"}
    I -->|"não"| J(["Fica visível para todos"])
    I -->|"sim"| K(["Fica em destaque na pergunta"])

    classDef tela fill:#f3f1eb,stroke:#0f1114,color:#0f1114
    classDef sistema fill:#2747d6,stroke:#2747d6,color:#f3f1eb
    classDef fim fill:#c2a060,stroke:#0f1114,color:#0f1114
    class B,C,E,F,G,X,Z tela
    class H sistema
    class J,K,W fim
```

"Sem resposta" é a pergunta que ainda não recebeu nenhuma resposta, no filtro e nas contagens. Com a primeira resposta ela sai dali, mesmo que nenhuma tenha sido aceita.

- **Pergunta aberta pelo fórum:** tem o mesmo endereço de qualquer conversa e tudo o que o espaço geral oferece, com um link para a aula e outro para voltar ao fórum. O minuto é um link que abre a aula naquele trecho.
- **Fórum vazio ou tudo respondido:** o primeiro explica que as perguntas nascem nas aulas; o segundo aparece com o filtro "Sem resposta".
- **Aula removida ou arquivada:** a pergunta continua no fórum, com "Aula removida" no lugar do link.
- **Conversas na página do curso:** são duas. Primeiro as perguntas sem resposta e depois as outras, sempre da mais recente para a mais antiga. Se o fórum estiver vazio, aparece só o link para abri-lo.
- **Aviso no catálogo:** "2 pessoas esperando ajuda no fórum" conta pessoas, não perguntas: quem tem duas perguntas sem resposta conta uma vez, e a própria pessoa não entra. Se não houver ninguém, o aviso não aparece.
- **Comunidade fora do ar:** a página do curso e o catálogo aparecem sem os dois, e sem mensagem de erro.
- **Quem vê os dois:** só quem tem acesso ao curso. Para os outros, e para visitantes, o curso aparece sem nada do fórum.

Quem abre o endereço do fórum sem ter acesso volta para a página do curso. A verificação é feita no servidor.

## 7. Incidente da semana (M2)

Um caso de produção para investigar ao longo da semana, em poucos minutos por vez: "o checkout ficou lento às 14h, sem deploy". A graça é montar o raciocínio, então não há pontos, tempo nem ranking.

```mermaid
flowchart TD
    A(["Abre o incidente"]) --> B{"Está logado?"}
    B -->|"não"| C["Login ou cadastro"] --> A
    B -->|"sim"| D{"Já foi publicado?"}
    D -->|"não"| E(["Página não encontrada"])
    D -->|"sim"| F{"A semana dele acabou?"}

    F -->|"não"| G["Situação, pistas que já saíram e causas possíveis"]
    G --> H["Abre uma pista"]
    H --> I["Registra a pista e mostra o conteúdo"] --> G
    G --> K["Dá ou troca o palpite"]
    K --> P["Grava o palpite atual e o primeiro"] --> G
    P --> V["Quadro de evidências: lê as dos outros"]
    V --> X["Liga uma pista que abriu a uma causa, com uma frase"]
    X --> Y["Publica no quadro"] --> V
    G -->|"sai da página"| J(["Volta outro dia, com pistas novas"])

    F -->|"sim"| Q{"Já respondeu?"}
    Q -->|"sim"| R
    Q -->|"não"| U["As 5 pistas e as causas possíveis"]
    U --> L{"Confirma? Não dá para trocar"}
    L -->|"não"| U
    L -->|"sim"| M["Grava o diagnóstico"] --> R

    R["Causa real, explicação e todas as pistas"] --> S["O que os outros escolheram e abriram, e quantos mudaram de ideia"]
    S --> Z["Quadro de evidências, só para ler"]
    Z --> T(["Curso relacionado, se houver"])

    classDef tela fill:#f3f1eb,stroke:#0f1114,color:#0f1114
    classDef sistema fill:#2747d6,stroke:#2747d6,color:#f3f1eb
    classDef fim fill:#c2a060,stroke:#0f1114,color:#0f1114
    classDef erro fill:#b80f14,stroke:#b80f14,color:#f3f1eb
    class C,G,H,K,R,S,U,V,X,Z tela
    class I,M,P,Y sistema
    class J,T fim
    class E erro
```

- **Quem participa:** todo membro com conta, sem matrícula em curso nenhum.
- **Quando sai:** um por semana, na segunda-feira, no fuso `America/Sao_Paulo`. Os anteriores continuam disponíveis na página Incidentes, no menu, com o ponto em que a pessoa está em cada um: não começou, investigando, palpite dado ou concluído.
- **Uma pista por dia:** são 5, de segunda a sexta, e saem à meia-noite, no mesmo dia para todos, também para admin. Quem chega depois encontra todas as que já saíram.
- **Pista que ainda não saiu:** mostra só o dia, "Sai na quinta-feira". O tipo e o título já são uma dica. Pelo endereço, é uma página que não existe.
- **Pistas:** depois que saem, mostram só o tipo e o título até ser abertas, como `LOG · worker de pagamentos`. A pessoa as abre na ordem que quiser, e dá para responder sem abrir nenhuma.
- **Causas possíveis:** de 4 a 6, visíveis desde o início, e só uma é a real.
- **Palpite:** vale durante a semana, sem página de confirmação, e dá para trocar até domingo, 23:59. Ficam guardados só o primeiro e o atual.
- **Causa real:** sai na segunda-feira seguinte, à meia-noite. Antes disso, ninguém a vê, nem a explicação, o curso relacionado ou quantas pessoas escolheram cada causa, também quem já deu palpite e o admin.
- **Palpite que chega depois do fim da semana:** não é gravado. Quem já tinha um vai para o resultado, com ele. Quem não tinha volta ao caso, com a causa ainda marcada e o aviso de que o diagnóstico agora é definitivo.
- **Quem não deu palpite a tempo:** investiga com as 5 pistas, dá um diagnóstico definitivo e vê o resultado na hora. Uma página à parte mostra a causa escolhida e avisa que não dá para trocar. "Voltar" leva ao caso, com a causa ainda marcada. Só confirmar grava.
- **Resultado:** mostra quantas pessoas escolheram cada causa, `3 DE 8`, e quantas abriram cada pista antes de ver a resposta. O total é de quem respondeu, contando a própria pessoa. Ela vê também a ordem em que abriu as suas e quantas das que deram palpite na semana mudaram de ideia. Quem voltou ao primeiro palpite não mudou.
- **Grupo pequeno:** com menos de 5 pessoas, só a escolha dela, a causa real e "Ainda há poucas pessoas para comparar". Com menos de 5 palpites na semana, nada sobre quem mudou.
- **Quadro de evidências:** cada um liga uma pista a uma causa, diz se a pista "Aponta para" a causa ou a "Descarta" e explica em uma frase, de até 280 letras. Só abre depois do palpite ou do diagnóstico, para cada um pensar antes de ler os outros: até lá, a tela diz isso, e nem quantas evidências há sai do servidor.
- **O que dá para ligar:** só uma pista que a própria pessoa abriu. A mesma pista serve a várias causas, uma vez em cada. Enquanto a pessoa escreve, abrir outra pista ou trocar o palpite não apaga nada, e a pista nova entra na lista do formulário.
- **Ordem do quadro:** por causa, na ordem do caso, também as que ninguém citou. Dentro de cada uma, pelo dia da pista e da mais antiga para a mais nova. Quem escreveu aparece com o nome e o que faz, ou "Conta removida". O palpite de quem escreveu não aparece.
- **O quadro depois da semana:** só leitura, a não ser para apagar a própria evidência, com a causa real marcada. Quem chega a um caso antigo o vê depois do próprio diagnóstico. Uma evidência nova ou editada que chega depois de domingo não é gravada, e a frase continua na tela.
- **Corrigir uma evidência:** até domingo, quem escreveu troca a frase e "Aponta para" ou "Descarta". A pista e a causa não mudam: para isso, apaga e publica outra. Apagar pode sempre, com uma página de confirmação, e não tem volta. Ninguém mexe na dos outros, nem o admin.
- **Se a sessão acabar ou o servidor falhar ao publicar ou salvar:** a página e a frase ficam, com um aviso.
- **Errar:** a tela explica o que apontava para a causa real, sem tom de reprovação.
- **Privacidade:** as contagens nunca trazem nomes, e o quadro não diz o palpite de ninguém.

## 8. Decida antes de ver (M5)

O vídeo pausa antes de uma decisão técnica: "que índice você criaria aqui?". A pessoa se compromete com um palpite e o vídeo responde.

```mermaid
flowchart TD
    A(["Assistindo à aula"]) --> B{"O vídeo chegou a uma decisão?"}
    B -->|"não"| A
    B -->|"sim"| C{"A pessoa já respondeu?"}
    C -->|"sim"| A
    C -->|"não"| M{"É matriculada?"}
    M -->|"não, é instrutor ou admin"| A
    M -->|"sim"| D["Pausa e mostra a pergunta abaixo do vídeo"]
    D -->|"pula"| E(["O vídeo continua"])
    D -->|"escolhe"| F["Grava a escolha"]
    F --> G{"Gravou?"}
    G -->|"não"| H["Avisa e oferece tentar de novo ou pular"] --> D
    G -->|"a pergunta mudou"| N["Mostra a pergunta atual, para escolher de novo"] --> D
    G -->|"a decisão saiu da aula"| P["Avisa, e o vídeo pode continuar"] --> E
    G -->|"sim"| I["Mostra como os outros se dividiram"]
    I -->|"continuar"| E

    classDef tela fill:#f3f1eb,stroke:#0f1114,color:#0f1114
    classDef sistema fill:#2747d6,stroke:#2747d6,color:#f3f1eb
    classDef fim fill:#c2a060,stroke:#0f1114,color:#0f1114
    classDef erro fill:#b80f14,stroke:#b80f14,color:#f3f1eb
    class D,I,N,P tela
    class F sistema
    class A,E fim
    class H erro
```

- **Onde a pergunta aparece:** logo abaixo do vídeo, que continua à vista. Se ela não couber na tela, a página rola até ela, e "Pular" e "Continuar" trazem o vídeo de volta.
- **Com o vídeo pequeno ao lado:** a página e a decisão não saem do lugar. "Pular" aparece com as opções dela na lista, e o aviso "O vídeo parou em uma decisão", com "Ver a decisão", abaixo do vídeo.
- **Não há certo ou errado na tela:** quem responde é o vídeo, logo depois da pausa.
- **Pular:** tem o mesmo destaque que responder e não é registrado. A decisão volta a pausar só se a pessoa passar de novo por aquele minuto.
- **Tocar pelo próprio player** com a pergunta aberta é o mesmo que pular.
- **Avançar o vídeo:** pular para um trecho depois da decisão não pausa. Ir pela página até o minuto dela, por uma pergunta da discussão, também não.
- **Duas decisões perto uma da outra:** aparecem uma de cada vez, na ordem do vídeo.
- **Tela cheia:** o vídeo sai dela para mostrar a pergunta. No iPhone, a página não consegue: o vídeo só pausa, tocar de novo segue em frente, e a decisão fica na lista.
- **Escrevendo na discussão:** o vídeo pausa, mas o cursor e a página não saem do lugar. O leitor de tela anuncia a pergunta.
- **Sair com a pergunta aberta:** na volta, o vídeo abre no minuto dela, e ela aparece de novo ao tocar. Quem pulou volta para onde o vídeo estava.
- **A escolha não chegou ao servidor:** a página avisa e oferece tentar de novo ou pular, com a opção ainda marcada. Se a sessão acabou, aparece o aviso de entrar de novo, e pular funciona.
- **Escolha única:** depois de ver a divisão, não dá para trocar. Em outra aba, vale a primeira escolha.
- **Divisão:** quantas pessoas escolheram cada opção, sem nomes. Quem é a primeira pessoa a responder vê só isso, sem barras. Antes de responder, nada dela chega à página.
- **A pergunta mudou com a página aberta:** nada é gravado, e a pergunta atual aparece, para escolher de novo. Se só o minuto mudou, a escolha vale.
- **Responder conta como começar a aula:** ela passa a ser a de "Continuar", do início.
- **Lista abaixo do vídeo:** mostra as decisões da aula, na ordem do vídeo: as pendentes com as opções, as respondidas com a divisão. Dá para responder por ali, inclusive quando o vídeo não carrega, e o vídeo não pausa mais naquele minuto.
- **Minuto de uma decisão:** leva o vídeo até lá sem pausar, com o caminho de volta. Aula sem decisões não mostra a lista.
- **Concluir a aula:** não depende de responder. O tempo parado na pergunta não conta como assistido.
- **Instrutor e admin sem matrícula:** veem a divisão direto na lista, sem responder e sem pausa. Sem respostas, a lista diz "Ninguém respondeu ainda".

## 9. Conversar no espaço geral (M3)

A página Comunidade reúne conversas entre todos os membros, sobre qualquer assunto do trabalho. Dúvida de aula continua no curso, onde estão o vídeo e os instrutores.

```mermaid
flowchart TD
    A(["Abre Comunidade"]) --> B{"Está logado?"}
    B -->|"não"| C["Login ou cadastro"] --> A
    B -->|"sim"| D["Conversas, da atividade mais recente para a mais antiga"]
    D --> E["Filtra por assunto ou sem resposta"]
    E --> F{"Há conversas?"}
    F -->|"não"| G["Aviso, com convite para começar uma"]
    F -->|"sim"| H["Abre uma conversa"]
    D --> H
    H --> I(["Lê ou responde"])
    D --> J["Começa uma conversa"]
    G --> J
    J --> K{"Tem texto e assunto?"}
    K -->|"não"| L["Mostra o erro no campo"] --> J
    K -->|"sim"| M["Publica para todos os membros"]
    M --> N["Respostas chegam em tempo real"]
    N --> O(["Quem começou pode marcar uma como aceita"])

    classDef tela fill:#f3f1eb,stroke:#0f1114,color:#0f1114
    classDef sistema fill:#2747d6,stroke:#2747d6,color:#f3f1eb
    classDef fim fill:#c2a060,stroke:#0f1114,color:#0f1114
    classDef erro fill:#b80f14,stroke:#b80f14,color:#f3f1eb
    class C,D,E,G,H,J tela
    class M,N sistema
    class I,O fim
    class L erro
```

- **Quem participa:** todo membro com conta, sem matrícula em curso nenhum. Visitante não vê as conversas.
- **Assunto:** um só, obrigatório, da mesma lista do primeiro acesso.
- **Ordem:** pela última resposta ou, sem nenhuma, pelo começo da conversa. No mesmo instante, a mais nova vem primeiro.
- **Texto:** até 5.000 caracteres, em Markdown: código, negrito, itálico, listas, citação e links `http` ou `https`, que abrem em outra aba. Título vira negrito, imagem vira o texto alternativo e HTML aparece como texto. Com mais de 20 níveis de citação ou lista, o texto aparece como foi escrito.
- **Publicar o mesmo texto de novo:** no mesmo assunto, abre a conversa que já existe; na mesma conversa, mostra a resposta que já existe.
- **Respostas:** da mais antiga para a mais nova. As dos outros chegam sem recarregar a página nem mexer no que a pessoa está escrevendo. O campo para responder vem antes delas, logo depois da conversa, e quem responde é levado à própria resposta, no fim da lista.
- **Resposta aceita:** só quem começou a conversa marca, troca e desfaz, e pode ser a própria resposta. Ela ganha a etiqueta "Resposta aceita" sem mudar de lugar, a lista mostra que a conversa foi resolvida, e a ordem da lista não muda.
- **Editar:** só quem escreveu, a qualquer momento. O texto ganha a marca "Editada", que não aparece se nada mudou. Mudar o assunto leva a conversa para o outro filtro, sem mudar a ordem da lista. Um texto igual a outro que a pessoa já publicou no mesmo lugar é recusado.
- **Apagar:** só quem escreveu, depois de confirmar em uma página que mostra o texto. Apagar uma conversa apaga também as respostas, de qualquer pessoa: fora de contexto elas não servem, e a página diz quantas são. Não dá para desfazer.
- **Conversa apagada com a página aberta:** "Esta conversa foi apagada" entra no lugar dela. O que a pessoa estava escrevendo continua à vista, sem ser publicado.
- **Sessão encerrada com a conversa aberta:** o texto fica na tela, com um aviso e o link para entrar em outra aba. Depois de entrar, dá para publicar.
- **Conta que não existe mais:** a conversa continua, com "Conta removida" no lugar do nome.
- **Separado dos cursos:** pergunta de aula não aparece aqui, nem na lista nem na contagem, porque só quem tem acesso ao curso pode vê-la.
- **Sem selo Instrutor:** o selo vale dentro do curso. Aqui a pessoa aparece com o que contou no primeiro acesso.
- **Filtros:** por assunto e "Sem resposta", que se combinam. "Sem resposta" é a conversa que ninguém respondeu, nem quem a começou.
- **Sem rolagem infinita:** 20 conversas por página.
- **Conversa aberta:** a página mostra só ela, sem a lista e os filtros.
- **A lista fica onde estava:** abrir uma conversa, responder ou aceitar uma resposta mantém os filtros e a página para quando a pessoa voltar. Se a conversa aberta deixa de caber no filtro, ela continua aberta e não aparece mais na lista.
