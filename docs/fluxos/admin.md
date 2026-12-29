# Fluxos do admin e do instrutor

[Voltar ao mapa geral](README.md)

O **admin** cria cursos, escolhe os instrutores e acessa todos os cursos. O **instrutor** monta, publica e responde dúvidas nos cursos em que foi colocado. Os dois também são membros: tudo em [aluno.md](aluno.md) vale para eles. Aqui está só o que têm a mais.

Os fluxos 3 a 7 valem para os dois.

Os incidentes vêm sempre do seed, sem tela de criação.

## Dar o papel de admin

Nenhuma tela dá esse papel. O responsável pelo app usa o terminal:

```bash
bin/rails runner 'Identity::User.find_by!(email: "ana@exemplo.com").update!(role: "admin")'
```

Para tirar, o mesmo comando com `"member"`. Vale a partir do próximo pedido da pessoa.

## 1. Entrar na gestão de cursos (M4)

```mermaid
flowchart TD
    A(["Abre a Gestão de cursos"]) --> B{"Está logado?"}
    B -->|"não"| C["Login"] --> A
    B -->|"sim"| D{"Quem é?"}
    D -->|"nem admin, nem instrutor"| E(["Página não encontrada"])
    D -->|"admin"| G["Todos os cursos: rascunhos, publicados, arquivados"]
    D -->|"instrutor de algum curso"| H["Só os cursos em que é instrutor"]
    G --> I(["Criar curso"])
    G --> K(["Editor do curso"])
    H --> J{"É instrutor do curso que abriu?"}
    J -->|"sim"| K
    J -->|"não, abriu pelo endereço"| E

    classDef tela fill:#f3f1eb,stroke:#0f1114,color:#0f1114
    classDef fim fill:#c2a060,stroke:#0f1114,color:#0f1114
    classDef erro fill:#b80f14,stroke:#b80f14,color:#f3f1eb
    class C,G,H tela
    class I,K fim
    class E erro
```

A verificação é feita no servidor a cada ação. Esconder o botão não basta. O link "Gestão", no menu, só aparece para quem é admin ou ensina em algum curso.

A lista mostra primeiro os rascunhos, depois os publicados e os arquivados, cada grupo em ordem alfabética.

## 2. Criar e montar o curso (M4)

Só o admin cria o curso e escolhe os instrutores. A partir do editor, instrutores e admin fazem o mesmo. As exceções são trocar a equipe e apagar um rascunho, que são só do admin.

```mermaid
flowchart TD
    A(["Criar curso"]) --> B["Título, descrição e assunto, que é opcional"]
    B --> R["Busca e escolhe um ou mais instrutores"]
    R --> C{"Tem título e pelo menos um instrutor?"}
    C -->|"não"| D["Mostra o erro"] --> B
    C -->|"sim"| E["Salva como rascunho"]
    E --> S["Instrutores passam a ver o curso"]
    S --> F["Editor do curso"]

    F --> G["Adiciona módulo"] --> F
    F --> H["Adiciona aula a um módulo"] --> I(["Ver fluxo 3"])
    F --> J["Arrasta, ou usa Subir e Descer"]
    J --> K["Salva a nova ordem"]
    K --> L{"Salvou?"}
    L -->|"sim"| F
    L -->|"não"| M["Volta à ordem anterior e avisa"] --> F
    F --> N["Remove módulo ou aula"] --> O(["Ver fluxo 5"])
    F --> P["Publica"] --> Q(["Ver fluxo 4"])

    classDef tela fill:#f3f1eb,stroke:#0f1114,color:#0f1114
    classDef sistema fill:#2747d6,stroke:#2747d6,color:#f3f1eb
    classDef fim fill:#c2a060,stroke:#0f1114,color:#0f1114
    classDef erro fill:#b80f14,stroke:#b80f14,color:#f3f1eb
    class B,F,G,H,J,N,P,R tela
    class E,K,S sistema
    class I,O,Q fim
    class D,M erro
```

A busca só encontra quem já tem conta, por parte do nome, sem diferenciar maiúsculas nem acentos, ou pelo e-mail inteiro. Mostra até 10 pessoas, com o nome e o que fazem, e nunca o e-mail. O admin pode se escolher como instrutor.

- **Limites:** título com até 120 letras e descrição com até 1.000. O que passa disso é recusado, sem cortar o texto.
- **Reenvio:** clicar duas vezes, ou enviar de novo depois de uma falha, não cria outro curso.
- **Falha ou sessão encerrada:** a página fica, com o que foi escrito e um aviso.

No editor, cada formulário abre no próprio lugar, e uma ação troca só o que mudou: dá para adicionar um módulo no meio de uma aula sem perder o texto. Vale o mesmo cuidado com reenvio, falha e sessão. O título de um módulo tem até 120 letras. Com duas pessoas adicionando ao mesmo tempo, as duas coisas ficam.

**Mudar a ordem** de um módulo ou de uma aula:

- **Arrastar:** pela alça ao lado do título, com o mouse ou com o dedo. Fora dela, a página rola normalmente. Uma linha mostra onde o item vai ficar, e Esc desiste.
- **"Subir" e "Descer":** uma posição por clique, também pelo teclado. O foco fica no botão, e o leitor de tela ouve a nova posição.
- **Para onde:** a aula pode ir para outro módulo do mesmo curso, também um vazio. A primeira de um módulo sobe para o fim do de cima, e a última desce para o começo do de baixo. O módulo leva as aulas dele.
- **Com um formulário aberto:** dá para mover também o item que está sendo editado, e o texto fica.
- **Se não salvou:** por falha ou sessão encerrada, a lista volta à última ordem salva e avisa.
- **Duas pessoas ao mesmo tempo:** valem as duas mudanças. Se o lugar escolhido não existe mais, porque outra pessoa removeu, arquivou ou moveu a aula de referência, nada é movido, e a lista mostra a ordem atual.
- **Aulas arquivadas:** não se movem nem contam na numeração.

### Trocar os instrutores

```mermaid
flowchart TD
    A(["Admin abre a equipe do curso"]) --> B{"O que quer fazer?"}
    B -->|"adicionar"| C["Busca a pessoa"] --> D["Cria o vínculo"]
    D --> E(["Acesso imediato ao curso e ao fórum"])
    B -->|"retirar"| F{"É o último instrutor?"}
    F -->|"sim"| G["Avisa: o curso precisa de um instrutor"] --> A
    F -->|"não"| H["Remove o vínculo"]
    H --> I{"Está matriculado no curso?"}
    I -->|"sim"| J(["Continua como aluno"])
    I -->|"não"| K(["Perde o acesso; as respostas ficam"])

    classDef tela fill:#f3f1eb,stroke:#0f1114,color:#0f1114
    classDef sistema fill:#2747d6,stroke:#2747d6,color:#f3f1eb
    classDef fim fill:#c2a060,stroke:#0f1114,color:#0f1114
    classDef erro fill:#b80f14,stroke:#b80f14,color:#f3f1eb
    class C tela
    class D,H sistema
    class E,J,K fim
    class G erro
```

- **Quem:** só o admin vê "Trocar instrutores" no editor. O instrutor vê os nomes; enviando o pedido direto, recebe "página não encontrada".
- **Adicionar:** a busca é a mesma da criação do curso. Quem já ensina não é duplicado, e quem era aluno continua com a matrícula e o progresso.
- **Retirar:** acontece na hora, sem confirmação, porque dá para adicionar de novo. Com uma página do curso aberta, o próximo envio da pessoa é recusado, e o que ela escrevia fica na tela.
- **O próprio admin:** pode se adicionar e se retirar, e tem acesso ao curso nos dois casos.
- **Dois admins ao mesmo tempo:** se cada um retira um dos dois últimos, um deles fica.

## 3. Criar uma aula (M4)

```mermaid
flowchart TD
    A(["Adicionar aula"]) --> B["Título e tipo"]
    B --> C{"Tipo"}
    C -->|"texto"| D["Escreve o conteúdo"]
    C -->|"vídeo"| E["Cola o link do YouTube"]
    E --> F{"O link é válido?"}
    F -->|"não"| G["Link não reconhecido"] --> E
    F -->|"sim"| H["Guarda só o ID do vídeo"]
    H --> I["Mostra a prévia"]
    I --> J{"O vídeo toca na prévia?"}
    J -->|"não"| K["Avisa: bloqueado, privado ou removido"] --> L
    J -->|"sim"| L
    D --> L{"Campos obrigatórios preenchidos?"}
    L -->|"não"| M["Mostra o erro"] --> B
    L -->|"sim"| N["Salva no fim do módulo"]
    N --> O(["Volta ao editor, sem recarregar"])

    classDef tela fill:#f3f1eb,stroke:#0f1114,color:#0f1114
    classDef sistema fill:#2747d6,stroke:#2747d6,color:#f3f1eb
    classDef fim fill:#c2a060,stroke:#0f1114,color:#0f1114
    classDef erro fill:#b80f14,stroke:#b80f14,color:#f3f1eb
    class B,D,E,I tela
    class H,N sistema
    class O fim
    class G,K,M erro
```

- **Texto:** em Markdown, com as mesmas marcações das conversas, até 20.000 letras. O título tem até 120. O que passa do limite é recusado, sem cortar.
- **Link do vídeo:** valem o endereço da página do vídeo e o de "Compartilhar", de vídeos comuns, shorts e transmissões, com ou sem o `https`. Link de playlist, de canal ou de outro site não é reconhecido. Ao editar, o link volta em um formato só, porque o banco guarda apenas o ID.
- **Prévia que não toca:** é só um aviso, e dá para salvar. O aluno vê o link para o YouTube no lugar do vídeo. Se a prévia nem carregar, por falta de rede ou por um bloqueador, a tela diz isso. A prévia não salva posição nem conclui aula.
- **Nome do canal:** a pessoa digita, com até 120 letras. Ele aparece no crédito abaixo do vídeo.
- **Curso publicado:** a tela avisa, antes de salvar, que os alunos verão a aula na hora.

## 4. Publicar (M4)

```mermaid
flowchart TD
    A(["Clica em Publicar"]) --> B{"Tem pelo menos uma aula?"}
    B -->|"não"| C["Avisa o que falta"] --> D(["Editor do curso"])
    B -->|"sim"| E{"Há módulo vazio?"}
    E -->|"sim"| F["Avisa: não aparecerá para alunos"]
    F --> G{"Publicar mesmo assim?"}
    G -->|"não"| D
    G -->|"sim"| H
    E -->|"não"| H["Muda para publicado"]
    H --> I(["Aparece no catálogo"])

    classDef tela fill:#f3f1eb,stroke:#0f1114,color:#0f1114
    classDef sistema fill:#2747d6,stroke:#2747d6,color:#f3f1eb
    classDef fim fill:#c2a060,stroke:#0f1114,color:#0f1114
    classDef erro fill:#b80f14,stroke:#b80f14,color:#f3f1eb
    class F tela
    class H sistema
    class D,I fim
    class C erro
```

- **Módulo que ficou vazio depois:** se outro módulo ficar sem aulas com a confirmação aberta, ela aparece de novo, com a lista atual.
- **Publicar duas vezes:** o curso fica publicado, sem erro.
- **Depois de publicar:** o editor mostra o link para a página do curso, que abre em outra aba.

### Estados do curso

```mermaid
stateDiagram-v2
    [*] --> Rascunho: admin cria
    Rascunho --> Publicado: publica com pelo menos 1 aula
    Publicado --> Rascunho: despublica, sem alunos
    Publicado --> Arquivado: arquiva
    Arquivado --> Publicado: publica de novo
    Rascunho --> [*]: admin apaga

    note right of Rascunho
        Só instrutores do curso
        e admin veem
    end note
    note right of Publicado
        No catálogo, aceita matrícula
    end note
    note right of Arquivado
        Fora do catálogo,
        matriculados continuam
    end note
```

Um curso que já teve alunos não volta para rascunho, então nunca chega ao estado em que pode ser apagado. O editor explica isso no lugar do link "Voltar para rascunho". Sem alunos, o link pede confirmação. Se alguém começa o curso no mesmo instante, só uma das duas coisas acontece.

- **Arquivar:** o admin e os instrutores podem, com uma confirmação. O curso sai do catálogo e das sugestões e não aceita matrícula nova. Quem já é aluno continua com as aulas, o progresso, o fórum e "Continuar" no Início; para os outros, a página do curso não existe mais.
- **Alguém começa o curso no instante em que ele é arquivado:** ou a pessoa se matriculou antes e continua com ele, ou não se matriculou.
- **Curso arquivado no editor:** dá para mudar tudo, com os mesmos avisos de um curso publicado, menos voltar para rascunho.
- **Publicar de novo:** segue as regras da primeira vez, com a pergunta sobre módulos sem aulas. Os alunos e o progresso são os mesmos.
- **Página desatualizada:** "Publicar" vale só para o estado que a página mostrava. Quem ainda vê "Rascunho" não traz de volta um curso que outra pessoa arquivou: nada muda, e a página mostra o estado atual.
- **Apagar rascunho:** só o admin, e só sem alunos. A confirmação lista os módulos e as aulas que saem junto e avisa que as perguntas feitas nele deixam de aparecer. Se algo entrou ou saiu depois, nada é apagado, e ela volta com a lista atual. Quem estava com o editor aberto vê, no próximo envio, que o curso não existe mais, e o texto fica.

## 5. Mudar um curso que já tem alunos (M4)

```mermaid
flowchart TD
    A(["Edita curso publicado"]) --> B{"O que muda?"}
    B -->|"título, texto ou ordem"| C["Salva"] --> D(["Alunos veem na hora"])

    B -->|"adiciona aula"| E["Entra como pendente"]
    E --> F(["Quem já concluiu o curso continua concluído"])

    B -->|"troca o vídeo"| Q{"Alguém já começou a aula, ou ela tem decisões?"}
    Q -->|"não"| C
    Q -->|"sim"| R["Avisa que a posição volta ao início e as decisões somem, e pede a confirmação"]
    R --> G["Zera a posição salva"]
    G --> H(["Quem já concluiu a aula continua concluído"])

    B -->|"remove aula"| I{"Algum aluno tem progresso nela?"}
    I -->|"não"| J["Pede confirmação"] --> K(["Apaga"])
    I -->|"sim"| L["Explica e oferece arquivar"]
    L --> M["Arquiva: sai do curso, histórico fica"]
    M --> N(["Progresso recalculado sem ela"])
    N -->|"restaura"| P(["Volta ao fim do módulo, com o progresso de cada um"])

    B -->|"remove módulo"| O{"Todas as aulas podem ser apagadas?"}
    O -->|"sim"| J
    O -->|"não"| L

    classDef tela fill:#f3f1eb,stroke:#0f1114,color:#0f1114
    classDef sistema fill:#2747d6,stroke:#2747d6,color:#f3f1eb
    classDef fim fill:#c2a060,stroke:#0f1114,color:#0f1114
    class J,L,R tela
    class C,E,G,M sistema
    class D,F,H,K,N,P fim
```

Uma aula com progresso de algum aluno não é apagada: "Remover" explica por quê e oferece arquivar. Para trocar de vídeo, ela pede uma confirmação. O título, o texto, o nome do canal e a ordem podem mudar sem aviso. Uma aula movida, também para outro módulo, leva o progresso e as perguntas, e a próxima aula de cada aluno segue a ordem nova. Sem progresso, a aula pode sair direto, também em um curso com alunos, e trocar de vídeo sem confirmação, se também não tem decisões.

- **Confirmação:** diz o título, quantas decisões no vídeo saem junto e, em um módulo, as aulas que saem com ele. Se alguém pôs ou tirou uma aula dele depois, nada é apagado nem arquivado, e a pergunta volta com a lista atual.
- **Última aula de um curso publicado ou arquivado:** não pode sair nem ser arquivada.
- **Aluno a quem só faltava a aula que saiu:** o curso dele passa a concluído. Quem já tinha concluído mantém a data.
- **Aula arquivada:** fica no editor, abaixo das outras do módulo, em "Arquivadas", com "Restaurar". Para os alunos, sai de tudo: página do curso, lista, contagens, próxima aula e Início. O endereço dela diz "Esta aula saiu do curso". As perguntas continuam no fórum, com "Aula removida", e aceitam respostas.
- **Restaurar:** devolve a aula ao fim do módulo, com o progresso que cada um tinha e com as decisões e respostas dela. Quem concluiu o curso sem ela, enquanto ela estava fora, volta a ter o curso em andamento, também se fez todas as outras aulas. Quem a tinha feito, ou já tinha concluído o curso antes de ela sair, continua concluído.
- **Remover um módulo em que alguém já começou uma aula:** as aulas dele são arquivadas, e o módulo fica no editor, sem os alunos o verem. Se nenhuma aula dele tem progresso, nem entre as arquivadas, ele pode ser removido.
- **Duas pessoas na mesma aula:** vale o último envio. Se uma remove o que a outra edita, a outra vê o aviso e não perde o texto.
- **Tipo da aula:** não muda depois de criada.

Trocar o vídeo de uma aula que alguém já começou, ou que tem decisões:

- **Confirmação:** o primeiro envio não salva nada. O formulário fica, com o aviso e o botão "Trocar o vídeo e salvar". Vale só para o vídeo que o aviso mostrou: se o link muda de novo, ele volta.
- **Posição:** a de todos volta ao início, e isso não se desfaz. Quem já concluiu a aula ou o curso continua com eles concluídos, e "Continuar" leva à mesma aula de antes.
- **Página aberta com o vídeo antigo:** ele continua tocando, e chegar ao fim dele conclui a aula. A posição não é mais salva, e a página avisa "O vídeo desta aula mudou", com o link para abrir a aula em outra aba.
- **Perguntas com minuto:** o minuto fica, com "do vídeo anterior" e sem link. Se o vídeo antigo voltar, o link volta.
- **Decisões da aula (M5):** deixam de aparecer e de pausar, porque os minutos são do vídeo antigo. O aviso diz quantas são, também em uma aula que ninguém começou, e o editor continua dizendo depois da troca. Se o vídeo antigo voltar, elas voltam, com as respostas, menos as arquivadas.

## 6. Responder dúvidas dos alunos (M3)

O instrutor chega ao fórum pela página do curso ou pela Gestão de cursos. Lá, cada curso publicado ou arquivado mostra quantas perguntas não têm nenhuma resposta, com o link para o fórum já filtrado por elas:

- **O que conta:** toda pergunta sem resposta, também a da própria pessoa e a de uma aula que saiu do curso. Uma pergunta com resposta não aceita não conta.
- **Nenhuma esperando:** aparece só "Abrir o fórum".
- **Rascunho:** não mostra nada, porque ainda não tem alunos.
- **Se a comunidade falhar:** a Gestão aparece inteira, sem a contagem.

```mermaid
flowchart TD
    A(["Gestão de cursos"]) --> L["Cada curso mostra quantas perguntas estão sem resposta"]
    L --> M["Fórum do curso"]
    M --> B["Filtro: sem resposta"]
    B --> C{"Há perguntas?"}
    C -->|"não"| D(["Tudo respondido"])
    C -->|"sim"| E["Abre a pergunta"]
    E --> F["Vê o trecho do vídeo, se houver minuto"]
    F --> G["Responde com o selo Instrutor"]
    G --> H["Aparece para o aluno em tempo real"]
    H --> I{"O aluno aceitou?"}
    I -->|"sim"| J(["Pergunta resolvida"])
    I -->|"não"| K(["Continua aberta para outras respostas"])

    classDef tela fill:#f3f1eb,stroke:#0f1114,color:#0f1114
    classDef sistema fill:#2747d6,stroke:#2747d6,color:#f3f1eb
    classDef fim fill:#c2a060,stroke:#0f1114,color:#0f1114
    class B,E,F,G,L,M tela
    class H sistema
    class D,J,K fim
```

## 7. Colocar uma decisão no vídeo (M5)

```mermaid
flowchart TD
    A(["Edita uma aula de vídeo"]) --> B["Decisões da aula"]
    B -->|"nova"| C["Toca a prévia até o ponto certo"]
    C --> D["Usa o minuto atual"]
    D --> E["Escreve a pergunta e de 2 a 4 opções"]
    E --> F{"Está completa e o minuto está livre?"}
    F -->|"não"| G["Mostra o erro"] --> E
    F -->|"sim"| H["Salva"]
    H --> I(["O vídeo passa a pausar ali"])

    B -->|"edita ou remove"| J{"Alguém já respondeu?"}
    J -->|"não"| K(["Muda ou apaga"])
    J -->|"sim, quer editar"| L["Só o minuto pode mudar"] --> M(["As respostas continuam valendo"])
    J -->|"sim, quer remover"| N["Arquiva: sai da aula, respostas ficam"]
    N --> O(["O vídeo não pausa mais ali"])

    classDef tela fill:#f3f1eb,stroke:#0f1114,color:#0f1114
    classDef sistema fill:#2747d6,stroke:#2747d6,color:#f3f1eb
    classDef fim fill:#c2a060,stroke:#0f1114,color:#0f1114
    classDef erro fill:#b80f14,stroke:#b80f14,color:#f3f1eb
    class B,C,D,E,L tela
    class H,N sistema
    class I,K,M,O fim
    class G erro
```

A pausa deve ficar logo antes de o vídeo explicar a escolha. Duas decisões ativas não podem ocupar o mesmo segundo. O minuto também pode ser digitado, para quando a prévia não carrega.

- **Minuto:** `12:34` ou, a partir de uma hora, `1:02:30`. Não pode ser `0:00`.
- **Texto:** a pergunta tem até 300 letras, e cada opção, até 120. Opções em branco são ignoradas, e duas não podem ser iguais.
- **Clique duplo em "Salvar decisão":** cria uma decisão só.
- **Onde ficam:** em cada aula de vídeo do editor, "Decisões" diz quantas são e abre a lista abaixo da aula. Aula de texto ou arquivada não tem.
- **Prévia:** "Usar o minuto atual" preenche o minuto com o ponto em que ela está. Se ela não carrega, o botão não aparece. Um minuto depois do fim do vídeo gera um aviso, e dá para salvar.
- **Com respostas:** o formulário mostra a pergunta e as opções sem campos. Se a primeira resposta chega com ele aberto, nada é salvo, e a tela explica.
- **Remover:** pede confirmação. Com respostas, diz quantas pessoas responderam e oferece arquivar. Uma decisão arquivada não volta, mas o minuto dela fica livre.
- **O vídeo da aula mudou com o formulário aberto:** nada é salvo. O texto fica, com a prévia do vídeo novo, para conferir o minuto e salvar de novo.
- **Duas pessoas na mesma decisão:** vale o último envio. Se uma a arquiva enquanto a outra edita, a outra vê o aviso, e nada muda.
