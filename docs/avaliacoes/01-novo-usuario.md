# Avaliação: novo usuário

Persona: 35 anos, joga sudoku de revista de vez em quando, nunca usou app de sudoku, Android médio, pouca paciência, não conhece termos como "candidatos". Avaliação feita pelas capturas em `tool/screenshots/out/` e pela leitura do código, sem rodar o app.

**Nota geral: 7/10.** O app é limpo, abre direto nos níveis, não tem propaganda nem cadastro, e salvar e continuar funcionam sem a pessoa pensar nisso. O que tira pontos é a primeira partida: nada diz o que fazer, várias ações não fazem nada e não avisam, o destaque de números iguais parece marcar erro, e números da pessoa e números do jogo têm a mesma aparência. Nenhum desses problemas impede de jogar, mas juntos fazem a persona achar que "o app não obedece" nos primeiros minutos.

## O que funciona bem

- **Primeira tela direta** (`pt_light_01`): "Dificuldade / Escolha um nível para começar" e quatro botões grandes com pontinhos de intensidade. A pessoa entende na hora.
- **Continuar** (`pt_light_02`): card com nível e tempo, botão laranja em destaque. Voltar depois é óbvio.
- **Proteção contra perder a partida** (`pt_light_03`): tocar num nível com partida em andamento pede confirmação.
- **Pausa clara** (`pt_light_07`): "Partida pausada", "00:00 · pausado", e um botão grande "Retomar". Ao voltar do segundo plano o jogo fica pausado (D55), então a pessoa não perde tempo.
- **Botões da barra com texto** (`pt_light_04`): Desfazer, Refazer, Lápis, Dica. "Lápis" é a palavra que essa persona usaria.
- **Erro visível sem depender só da cor**: o número errado fica vermelho, em negrito e sublinhado (`pt_light_04`, 5 na linha 1).
- **Configurações curtas** (`pt_light_09`) e escolha de idioma simples (`pt_light_10`).
- **Desfazer sobrevive a fechar o app** (D37). A persona nem vai perceber, mas não vai se frustrar.

## Problemas

### NU-01 · Destaque de números iguais parece marcação de erro
- **Severidade:** Alta
- **Onde:** `pt_light_05`, `pt_light_06`, `pt_dark_05`. Cores em `lib/presentation/theme/sudoku_tokens.dart:35` (claro `#FFD9C7`) e `:52` (escuro `#5A2412`), aplicadas em `lib/presentation/widgets/board_painter.dart:92`.
- **O que acontece:** ao selecionar um 4, os outros 4 do tabuleiro ganham um fundo salmão (claro) ou vermelho-escuro (escuro). O erro de verdade é texto vermelho (`#C2310A` / `#FF7A50`). No tema escuro, os 4 corretos em `pt_dark_05` parecem mais "errados" do que o 5 errado.
- **Por que atrapalha:** quem nunca usou app vê vermelho/laranja como "você errou". Vai apagar números certos ou desconfiar do app.
- **Sugestão:** usar um tom neutro ou frio para "mesmo número" (por exemplo um bege mais escuro que `highlight`, ou um azul claro), deixando a família vermelha só para erro. Conferir também o contraste do texto sobre essa cor.

### NU-02 · Números do jogo e números da pessoa têm a mesma aparência
- **Severidade:** Alta
- **Onde:** `pt_light_04` a `06`. `lib/presentation/widgets/board_painter.dart:130-140`: mesma cor (`ink`), só o peso muda (600 nas pistas, 500 nos do jogador), D49.
- **O que acontece:** na captura não dá para saber se o 1 da linha 2, coluna 4, foi digitado ou veio no jogo. A diferença 600/500 não aparece no celular.
- **Por que atrapalha:** na revista a pessoa distingue o impresso do que escreveu a lápis/caneta. Aqui ela não sabe o que pode apagar, e tocar "Apagar" numa pista não faz nada (ver NU-04).
- **Sugestão:** pintar os números do jogador com outra cor (por exemplo um tom de tinta azulada ou o `inkMuted` mais forte) e manter as pistas em `ink`. É a convenção de quase todo app de sudoku.

### NU-03 · Nada diz o que fazer na primeira partida
- **Severidade:** Média
- **Onde:** `pt_light_04` (jogo sem seleção). Não há nenhum texto de ajuda em `lib/l10n/app_pt.arb`.
- **O que acontece:** a partida abre sem célula selecionada e sem instrução. Se a pessoa toca primeiro no número e depois na casa (como muita gente tenta), nada é escrito: a tecla sem seleção só destaca o número (D51, `lib/presentation/controllers/game_controller.dart:161-163`).
- **Por que atrapalha:** a persona é impaciente. Os primeiros toques não fazem nada visível, e ela conclui que o app está quebrado.
- **Sugestão:** no espaço vazio entre a barra e o teclado (ver NU-09), mostrar uma linha discreta enquanto não houver célula selecionada: "Toque numa casa e depois num número". Isso não cria tela nova. Um tutorial ou tela de ajuda **contraria a PRD** ("sem telas intermediárias", RNF09).

### NU-04 · Toques que não fazem nada e não avisam
- **Severidade:** Média
- **Onde:** `lib/domain/usecases/place_number.dart:15` (número sobre uma pista), `lib/domain/usecases/toggle_note.dart:14` (lápis numa casa preenchida, D23), `lib/domain/usecases/erase_entry.dart:12` (apagar uma pista), `game_controller.dart:161-163` (número sem casa selecionada).
- **O que acontece:** nos quatro casos o toque é ignorado em silêncio. A vibração leve de tecla acontece mesmo assim (`game_controller.dart:160`), então parece que funcionou.
- **Por que atrapalha:** sem retorno, a pessoa toca de novo, depois desiste. Pior no lápis: em `pt_light_06` o lápis está ligado com uma casa preenchida selecionada, e tocar números ali não faz nada.
- **Sugestão:** dar um retorno mínimo. Por exemplo, um leve "tremor" da célula, ou uma mensagem curta ("Esse número faz parte do jogo", "Apague o número antes de anotar"). E não vibrar como tecla aceita quando nada mudou.

### NU-05 · Modo lápis pouco evidente
- **Severidade:** Média
- **Onde:** `pt_light_06` comparado com `pt_light_05`. `lib/presentation/widgets/number_pad.dart` não recebe o estado do lápis.
- **O que acontece:** a única diferença é o botão "Lápis" escuro. O teclado continua igual.
- **Por que atrapalha:** a persona liga o lápis, esquece, e fica sem entender por que o número saiu pequenininho, ou por que não sai nada (NU-04). Também não sabe o que "Lápis" faz antes de tocar.
- **Sugestão:** mudar o visual do teclado no modo lápis: números menores ou em cinza, ou um ícone de lápis pequeno em cada tecla. Opcionalmente, uma vez só, a legenda "Lápis ligado: os números viram anotações".

### NU-06 · Borracha sem nome e com ícone de "backspace"
- **Severidade:** Média
- **Onde:** `pt_light_04`, canto inferior direito. `lib/presentation/widgets/number_pad.dart:71` (ícone `backspace_outlined`, sem texto e com fundo transparente; o rótulo "Apagar", na linha 68, só existe para o leitor de tela).
- **O que acontece:** Desfazer, Refazer, Lápis e Dica têm nome. A borracha é só um ícone de teclado de computador, sem fundo de botão.
- **Por que atrapalha:** a persona procura uma "borracha". O ícone ⌫ parece "apagar o último", e o fundo transparente nem parece botão.
- **Sugestão:** usar um ícone de borracha e escrever "Apagar" embaixo, como nas outras ferramentas, ou levar a borracha para a barra de ações e deixar o teclado só com números.

### NU-07 · Anotações do lápis muito pequenas e claras
- **Severidade:** Baixa
- **Onde:** `pt_light_04` (linha 2, colunas 2 e 3). `lib/presentation/widgets/board_painter.dart:153`: no máximo 11 px, cor `inkMuted`.
- **O que acontece:** os números de rascunho mal se leem na captura de 390 px de largura.
- **Por que atrapalha:** num Android médio, ao ar livre, a persona não enxerga o que anotou.
- **Sugestão:** subir para cerca de 12–13 px quando a célula permitir e usar um cinza mais escuro.

### NU-08 · Configurações com as chaves no meio da linha
- **Severidade:** Baixa
- **Onde:** `pt_light_09`. `lib/presentation/screens/settings_screen.dart:217-226`: `Expanded(rótulo)` + `Flexible(chave)` dividem a linha ao meio.
- **O que acontece:** as chaves ficam por volta da metade da largura, com espaço vazio à direita, e "Ocultar números completos no teclado" quebra em 3 linhas sem necessidade.
- **Por que atrapalha:** parece mal acabado, e a quebra torna o texto mais difícil de ler.
- **Sugestão:** trocar `Flexible(child: trailing)` por `trailing` direto (sem flex), deixando o rótulo com todo o espaço que sobra.

### NU-09 · Espaço vazio grande entre a barra e o teclado
- **Severidade:** Baixa
- **Onde:** `pt_light_04`: cerca de 150 px vazios entre "Desfazer… Dica" e o teclado.
- **O que acontece:** o tabuleiro e a barra ficam em cima e o teclado é empurrado para baixo, com um buraco no meio.
- **Por que atrapalha:** visualmente parece que falta algo. Não impede de jogar.
- **Sugestão:** aproveitar o espaço para a dica de NU-03, ou distribuir o espaço (barra mais perto do teclado).

### NU-10 · Rótulos cortados com fonte ampliada
- **Severidade:** Baixa
- **Onde:** `pt_light_13`: "Desf…" e "Refa…". `lib/presentation/widgets/game_toolbar.dart:115` (`maxLines: 1` com reticências).
- **O que acontece:** com a fonte do sistema em 2×, a barra corta os nomes. D75 diz "sem estouro", e de fato não estoura: corta.
- **Por que atrapalha:** quem aumenta a fonte é justamente quem mais precisa ler o nome do botão.
- **Sugestão:** limitar a escala da barra (como já é feito na linha do cronômetro, `game_screen.dart:94-95`) ou permitir duas linhas.

### NU-11 · Erros: contador sem contexto
- **Severidade:** Baixa
- **Onde:** `pt_light_04` ("Erros 1" em vermelho). `lib/presentation/screens/game_screen.dart:240`. D26 (desfazer não devolve o erro).
- **O que acontece:** (a) nada diz que não há limite de erros; (b) desfazer um número errado tira o número, mas o contador continua em 1; (c) com "Destacar erros" desligado, o contador sobe e continua vermelho, sem mostrar onde está o erro.
- **Por que atrapalha:** quem vem de outros apps teme "3 erros e acabou". E "desfiz, mas o erro continua" parece bug.
- **Sugestão:** manter as regras, que a PRD fixa (RF10, RF14, regra da borracha), e só explicar melhor. Por exemplo, mostrar "Erros: 1" em cinza quando o destaque estiver desligado. Mudar a contagem ao desfazer **contraria a PRD**.

### NU-12 · Dica pode preencher uma casa diferente da escolhida
- **Severidade:** Baixa
- **Onde:** `lib/domain/usecases/request_hint.dart` e D27.
- **O que acontece:** se a casa selecionada for uma pista ou já estiver certa, a dica preenche a primeira casa vazia ou errada de cima para baixo e move a seleção para lá.
- **Por que atrapalha:** a persona escolheu uma casa e a ajuda aparece em outro canto, sem explicação. Pode nem perceber onde foi.
- **Sugestão:** quando a dica for para outra casa, dar um destaque curto (piscar a célula).

### NU-13 · Textos que soam estranhos ou técnicos
- **Severidade:** Baixa
- **Onde:** `lib/l10n/app_pt.arb`.
- **O que acontece e sugestões:**
  - `:17` "A partida Médio, com 00:00 de jogo, será apagada…" (`pt_light_03`). Melhor: "A partida no nível Médio (00:00 de jogo) será apagada para começar uma nova." O diálogo também não diz qual nível novo vai começar.
  - `:46` "Feedback" (`pt_light_09`): termo em inglês. Melhor: "Vibração e som".
  - `:42` "Tempo · Fácil · Erros: 0" (`pt_light_08`): "Tempo" solto parece rótulo esquecido. Melhor: "Fácil · 0 erros".
  - `:57` "Ocultar números completos no teclado": a persona pode não entender "completos". Melhor: "Esconder do teclado os números já completos".
  - `:41` "Partida concluída" é seco. Um "Parabéns!" simples não é gamificação e agrada.

### NU-14 · "Descartar" é o botão em destaque no diálogo
- **Severidade:** Baixa
- **Onde:** `pt_light_03`. `lib/presentation/widgets/discard_dialog.dart:36` (`PrimaryButton` laranja para "Descartar").
- **O que acontece:** a ação destrutiva é o botão grande e colorido. "Cancelar" é só texto.
- **Por que atrapalha:** a persona impaciente toca o botão chamativo por reflexo e perde a partida.
- **Sugestão:** deixar "Descartar" como botão de texto na cor de erro e "Cancelar" neutro, ou inverter o destaque.

### NU-15 · Ícone de pausa sem texto e menu "⋯" com um item só
- **Severidade:** Baixa
- **Onde:** `pt_light_04`. `lib/presentation/screens/game_screen.dart:120` (pausa só com ícone) e `:292` (menu com só "Configurações").
- **O que acontece:** o símbolo ⏸ pequeno ao lado do tempo é a única forma de pausar. O "⋯" abre um menu com uma opção só.
- **Por que atrapalha:** é pouca coisa, mas é um toque a mais até as configurações, e o ícone de pausa é fácil de não notar.
- **Sugestão:** trocar o "⋯" por um ícone de engrenagem direto (igual à tela inicial).

## Ideias para depois da v1

- **Mostrar o tabuleiro resolvido na tela de conclusão** (`pt_light_08` mostra só o tempo). Quem joga em revista gosta de olhar o jogo pronto.
- **Remover anotações automaticamente**: ao colocar um 5, apagar os 5 de rascunho da mesma linha, coluna e bloco. Hoje isso não existe (`lib/domain/entities/cell.dart:42` só limpa a própria célula).
- **Mostrar quantos faltam de cada número** (um número pequeno em cada tecla).
- **Modo "número primeiro"**: escolher o número e depois tocar nas casas. Hoje a tecla sem seleção só destaca (D51).
- **Ajuda opcional "Como jogar"** dentro das Configurações, sem abrir sozinha. Uma tela de ajuda **contraria a PRD** (sem telas intermediárias), por isso fica para depois e deve ser discutida.
- **Esconder o tempo na conclusão quando o cronômetro estiver desligado** (`completion_screen.dart:76` sempre mostra). **Contraria a PRD** (RF13 pede o tempo), mas quem desligou o cronômetro quer jogar sem pressão.
- Estatísticas e conquistas **contrariam a PRD** (RF14 e "fica fora da v1") e não são sugeridas.

## Não pude verificar

- **Mensagem de falha na geração**: em `pt_light_11` o texto do aviso aparece como blocos brancos, por causa das fontes de teste (`tool/screenshots/screenshots_test.dart:34`). Pelo ARB (`app_pt.arb:20`) o texto é "Não foi possível criar o puzzle." com "Tentar de novo". Isso é artefato da captura, não do app.
- **Cronômetro correndo**: todas as capturas mostram 00:00 (dados de teste).
- **Vibração e som** (D57): não dá para sentir nem ouvir pelas capturas.
- **Fonte real do celular**: as capturas usam Roboto. Em aparelhos com outra fonte do sistema, a diferença de peso entre pistas e números do jogador (NU-02) pode ser ainda menor.
- **Tempo de abertura e de geração num Android médio** (RNF05): não medido em aparelho (D19).
- **Gesto de voltar do Android, retorno de segundo plano e retomada depois de o sistema matar o app**: só pelo código (`game_screen.dart` com `PopScope`, `game_controller.dart:271` e D55). Parece correto, mas não vi em uso.
- **Toque no tabuleiro em tela pequena**: não sei se as células (~40 px num celular de 360 px) são fáceis de acertar com o dedo.
