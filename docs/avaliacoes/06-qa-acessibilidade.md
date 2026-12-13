# Avaliação: QA e acessibilidade

O app é sólido nos fluxos principais e nos casos de borda do domínio. Pausa, voltar do Android, falha de geração na tela inicial, dica com o tabuleiro cheio e arquivo ilegível (pelos testes de dados existentes) se comportam bem. Para quem joga sem enxergar, a base existe: as 81 células têm rótulo, ação de toque e uma ordem de leitura correta. Mesmo assim, não dá para jogar de verdade. Nenhuma mudança de estado é anunciada (erro, acerto, dica, pausa, conclusão), o lápis desligado não aparece como alternância e o tabuleiro tem um nó clicável sem rótulo. Achei também dois problemas de ciclo de vida: num deles o cronômetro conta o tempo em segundo plano; no outro, a partida volta a correr sem passar por "Retomar". E o erro na célula selecionada fica ilegível no tema escuro (1,43:1). **Nota: 6,5/10.**

Método: testes de widget temporários (harness e fakes do projeto), `meetsGuideline` (`androidTapTargetGuideline`, `labeledTapTargetGuideline`, `textContrastGuideline`) a 360×720 nos dois temas, gravação do canal `SystemChannels.accessibility` para captar anúncios, contraste calculado a partir de `lib/presentation/theme/sudoku_tokens.dart` e leitura das capturas em `tool/screenshots/out`. O arquivo de teste foi apagado no final. A suíte existente passa: app com 115 testes, motor com 38.

## O que funciona bem

- **Ordem de leitura do TalkBack na tela de jogo** (comprovado): título, cronômetro, "N erros", as 81 células em ordem de leitura, depois Desfazer, Refazer, Lápis, Dica, Número 1–9 e Apagar.
- **Rótulos das células** com posição e conteúdo: "Linha 1, coluna 3: 1, errado", "…: 5, fixo", "…: rascunho 2 7", "…: vazia". Também expõem o estado *selecionado* e a ação de toque. Com o destaque de erros desligado, o rótulo deixa de dizer "errado", o que é coerente com a tela.
- **Botão voltar do Android** (comprovado em todas as telas):
  - Jogo rodando: pausa, salva e vai ao início.
  - Jogo pausado: vai ao início.
  - Diálogos de descarte e de idioma: fecham sem efeito.
  - Configurações abertas pelo início: voltam ao início.
  - Configurações abertas pelo jogo: voltam ao jogo.
  - Conclusão: vai ao início, sem "Continuar".
  - Início: devolve o controle ao sistema.
- **Erro não depende só da cor**: peso 700 e sublinhado (`board_painter.dart:129-141`). O contador de erros tem um rótulo único ("1 erro").
- **Interruptores das configurações**: `MergeSemantics` lê rótulo e estado ligado/desligado ("Vibração, ativado"). Os segmentos de tema expõem rótulo e *selecionado*.
- **Falha de geração na tela inicial**: a SnackBar é *live region* (o TalkBack lê) e oferece "Tentar de novo". A partida anterior só some se a nova for gerada.
- **Arquivo de partida ilegível ou JSON inválido** abre sem partida salva. Não reproduzi; a evidência é `test/data/file_game_repository_test.dart` e `game_session_codec_test.dart`, verdes na suíte. A exceção é o arquivo válido porém incoerente (QA-09).
- **Dica com o tabuleiro cheio e com erros** (comprovado: 81 células preenchidas, 3 erradas, 3 dicas): corrige os erros e conclui a partida. Dicas repetidas concluem o jogo. Desfazer depois da conclusão é impossível por construção: os casos de uso ignoram partidas concluídas e a tela já mudou.
- **Toques rápidos**: o mesmo número duas vezes não conta erro de novo (D24). Não consegui reproduzir dois diálogos com dois toques num nível com partida ativa: o segundo toque não chegou ao alvo no teste.
- **Contraste de todo o texto comum passa** na AA. Exemplos: `ink`/`surface` 16,8:1; `inkMuted`/`surfaceRaised` 6,3:1 no claro e 7,4:1 no escuro; `onAccent`/`accent` 5,25:1 e 5,41:1; rascunho (`inkMuted`) sobre `accentSoft` 5,6:1 e 5,5:1. A `textContrastGuideline` passou em todas as telas, nos dois temas.
- **Alvos de toque**: barra de ações com altura de 48, teclado com 52, níveis com 60, botões de ícone com 48×48. Fora o tabuleiro e o seletor de tema (QA-04), tudo passou na `androidTapTargetGuideline`.
- **Troca de idioma ou tema durante a partida**: os rótulos das células passam ao novo idioma na hora (comprovado, mesmo sem pausar). O tema, inferi pela leitura: `shouldRepaint` compara os tokens.

## Problemas

### QA-01: Nenhuma mudança de estado é anunciada ao leitor de tela. Alta, comprovado.
- **Onde:** `game_controller.dart:156-170` (`inputNumber`), `:190-202` (`hint`), `:221-235` (`_complete`); `game_screen.dart:216-249` (`_MistakesLabel` sem `liveRegion`); `completion_screen.dart:64` (título sem `header` nem anúncio).
- **Passos:** com o TalkBack, selecionar a célula L1C3, tocar duas vezes em "Número 1" (errado). Depois pausar, retomar e concluir com dicas.
- **Esperado:** algo como "Linha 1, coluna 3: 1, errado. 1 erro" ao errar. "Partida pausada" ao pausar. "Partida concluída, 05:23" ao concluir. O RF10 pede "avisar cada erro".
- **Obtido:** o canal de acessibilidade só recebeu eventos `tap`. Nenhum `announce` no erro, na pausa, na dica ou na conclusão. O nó "1 erro" não é *live region*. O foco fica na tecla, e o resultado da jogada só se descobre voltando ao tabuleiro, a até 81 deslizes de distância. O aviso de erro hoje é só vibração (e som, desligado por padrão).
- **Correção:** depois de cada jogada, chamar `SemanticsService.announce` com o novo rótulo da célula e, se for o caso, a contagem de erros. Fazer o mesmo na pausa, na dica ("Dica: linha 4, coluna 2, 7") e na conclusão. Marcar o contador como `liveRegion` e o título da conclusão como `header`, com `namesRoute`.

### QA-02: A dica que pula para outra célula não avisa onde mexeu. Média, comprovado.
- **Onde:** `request_hint.dart:28-30,40-45` (D27) e `game_controller.dart:190-202`.
- **Passos:** selecionar uma pista (L1C1) e tocar em Dica.
- **Esperado:** saber qual célula foi revelada.
- **Obtido:** a célula 2 (L1C3) é preenchida e passa a ser a selecionada, sem nenhum anúncio. Quem enxerga vê a seleção pular. Quem usa o TalkBack não fica sabendo.
- **Correção:** anunciar a célula revelada (ver QA-01) e, de preferência, mover o foco de acessibilidade para ela.

### QA-03: Erro na célula selecionada fica ilegível no tema escuro (1,43:1). Média, calculado a partir dos tokens.
- **Onde:** `board_painter.dart:129-133`. O teste `isError` vem antes do teste de seleção, então a cor `error` vale também na célula selecionada.
- **Passos:** tema escuro, digitar um número errado. A célula continua selecionada (é o estado normal logo após errar).
- **Esperado:** pelo menos 3:1. Os dígitos têm cerca de 24 px em peso 700, o que conta como texto grande.
- **Obtido:** `error` #FF7A50 sobre `selectedCell` #D8BE8A dá **1,43:1**. No tema claro, #C2310A sobre #D8BE8A dá 3,12:1, que passa por pouco. O sublinhado ajuda, mas o dígito em si quase some, e é exatamente o que o jogador quer conferir. A `textContrastGuideline` não pega esse caso porque o texto é desenhado no `CustomPainter`.
- **Correção:** na célula selecionada com erro, usar `onSelectedCell` (9,9:1) com o sublinhado, ou criar um token `errorOnSelected` escuro (por exemplo #8A1F00, 5,12:1 sobre #D8BE8A).

### QA-04: Alvos de toque abaixo de 48 dp. Média, comprovado.
- **Onde:** células do tabuleiro (`game_screen.dart:155-166`, lado = largura disponível / 9) e segmentos de tema (`settings_screen.dart:334`, `height: 40`).
- **Passos:** `meetsGuideline(androidTapTargetGuideline)` a 360×720.
- **Esperado:** 48×48 dp, a recomendação do Android e o que a PRD pede ("áreas de toque grandes", RNF08).
- **Obtido:**
  - Células com **36,4×36,4 dp** a 360 de largura e 39,8 a 390 (falham as 81).
  - Segmentos Claro, Escuro e Sistema com **96×40 dp**.
  - Os dois passam no mínimo do WCAG 2.2 AA (2.5.8, 24 px), mas não no critério do projeto.
- **Correção:** nos segmentos, `height: 48` (o container já tem 4 de padding). No tabuleiro a grade 9×9 limita o tamanho. Recomendo documentar a exceção como decisão e compensar com navegação por leitor de tela (QA-01 e QA-06).

### QA-05: O lápis desligado não aparece como alternância. Média, comprovado.
- **Onde:** `game_toolbar.dart:95`, `toggled: selected ? true : null`.
- **Passos:** focar Lápis com o TalkBack, desligado e depois ligado.
- **Esperado:** "Lápis, desativado" e "Lápis, ativado". As teclas numéricas mudam de efeito conforme esse modo.
- **Obtido:** desligado, o nó tem `isButton` mas não tem `hasToggledState`: é lido como um botão comum. Só ligado aparece `hasToggledState, isToggled`. As teclas dizem "Número 4" nos dois modos.
- **Correção:** usar `toggled: selected` e, opcionalmente, mudar a dica das teclas no modo lápis ("Anotar 4").

### QA-06: Nó clicável sem rótulo cobrindo o tabuleiro. Média, comprovado.
- **Onde:** `sudoku_board.dart:52-58`. O `GestureDetector(onTapDown)` cria um nó com ação `tap` e sem rótulo, além dos 81 nós do painter.
- **Passos:** `labeledTapTargetGuideline` na tela de jogo.
- **Obtido:** falha com o nó `Rect(16,132,344,460), actions:[tap]`, sem rótulo. O TalkBack pode focar um nó vazio do tamanho do tabuleiro (inferido). Ativá-lo seleciona a célula central em silêncio: com `performAction(tap)` nesse nó, `selected` passou a 40 (L5C5).
- **Correção:** envolver o `GestureDetector` em `Semantics(container: true, label: 'Tabuleiro')` sem ação, ou usar `excludeFromSemantics: true`, deixando as ações só nos nós das células.

### QA-07: O cronômetro corre com o app em segundo plano se a geração terminar depois de sair do app. Média, comprovado.
- **Onde:** `game_controller.dart:105-115` (`startNew` chama `_startClock` sem verificar o ciclo de vida) e `:75` (só existe `onHide`).
- **Passos:** tocar em "Difícil" e, antes de o puzzle ficar pronto, ir para a tela inicial do Android. Voltar ao app depois.
- **Esperado:** a partida nasce pausada, ou pausa ao terminar a geração, como no fluxo "Pausar" e na D55.
- **Obtido:** com um gerador controlado, o `onHide` dispara sem partida e não faz nada. A geração termina com o app oculto e deixa `isRunning=true, isPaused=false`. Ao voltar, a partida não está pausada e o tempo em segundo plano foi contado. A janela é curta (milissegundos no PC), mas em aparelho lento ou no Especialista é plausível.
- **Correção:** depois do `await`, conferir `WidgetsBinding.instance.lifecycleState` e, se não for `resumed`, iniciar pausado e salvar.

### QA-08: Ir para segundo plano nas Configurações abertas pelo jogo retoma o cronômetro sozinho. Baixa, comprovado.
- **Onde:** `game_screen.dart:55-60`. `openSettings` guarda `wasRunning` e chama `resume()` ao voltar.
- **Passos:** jogo rodando, menu ⋯, Configurações, botão Início do Android, reabrir o app, voltar ao jogo.
- **Esperado:** a D55 diz que, depois do segundo plano, a partida fica pausada até tocar em "Retomar".
- **Obtido:** `isPaused=false, isRunning=true`. O jogo volta correndo, sem passar pela tela de pausa.
- **Correção:** em `openSettings`, só retomar se o app não tiver passado por `onHide` nesse meio-tempo (um contador ou flag de "pausado pelo sistema").

### QA-09: Arquivo salvo adulterado pode criar uma partida impossível de terminar. Baixa, comprovado.
- **Onde:** `game_session_codec.dart:52-82`. O codec não confere a coerência entre pistas e solução, nem entre as pistas das pilhas de desfazer e as do tabuleiro.
- **Passos:** pegar um JSON válido e trocar um dígito de `solution` numa posição de pista.
- **Esperado:** pela D39 ("um arquivo adulterado não pode criar um estado impossível"), descartar o arquivo.
- **Obtido:** o arquivo é aceito. A pista aparece como erro (`isMistakeAt(0)=true`), as dicas preenchem todo o resto e a partida nunca conclui (`completo=false, vazias=0`). Um tabuleiro de desfazer com outras pistas também passaria e "desfixaria" números ao desfazer (inferido).
- **Correção:** no `decode`, exigir que toda pista do tabuleiro (e de cada snapshot) seja igual à solução, que as pistas das pilhas sejam as mesmas e que a solução seja um Sudoku válido (o motor já tem o validador).

### QA-10: Dois toques em "Nova partida" geram duas partidas. Baixa, comprovado.
- **Onde:** `completion_screen.dart:36-37`. `newGame` não testa `_starting` na entrada, ao contrário de `home_screen.dart:31`.
- **Passos:** na conclusão, tocar duas vezes rápido em "Nova partida".
- **Obtido:** `generator.requested.length == 2`: duas gerações, dois salvamentos e dois `context.go`. A segunda partida substitui a primeira sem aviso.
- **Correção:** `if (_starting) return;` no início de `newGame`.

### QA-11: Fonte ampliada corta rótulos e não amplia o tabuleiro. Média, comprovado pela captura e por teste.
- **Onde:** `game_toolbar.dart:113-116` (`maxLines: 1` com reticências), `board_painter.dart:136,153` (tamanhos fixos).
- **Passos:** fonte do sistema em 2×, 360×720, tela de jogo em pt.
- **Obtido:**
  - A barra mostra "Desf…" e "Refa…" (`pt_light_13_jogo_fonte_2x.png`). "Lápis" e "Dica" cabem. O `large_text_test` não pega o corte porque reticências não lançam exceção.
  - Os dígitos do tabuleiro (≤28 px) e o rascunho (**11 px**) ignoram a escala. O rascunho de 11 px fica pequeno para baixa visão.
  - Já o teclado numérico amplia o dígito: é um `Text` sem limite de escala, como mostra a captura. A D75 diz o contrário, mas aqui o comportamento é bom.
- **Correção:** a 2×, rótulos em até 2 linhas ou só o ícone com `tooltip`. Dígitos e rascunho do tabuleiro com `textScaler` limitado (por exemplo `clamp(maxScaleFactor: 1.3)` sobre o tamanho base, até o limite da célula).

### QA-12: Contraste não textual baixo nas linhas finas e nos destaques. Baixa, calculado.
- **Onde:** `board_painter.dart:100` (`lineSoft`) e `_backgroundFor`.
- **Obtido (WCAG 1.4.11 pede 3:1):**
  - Linhas finas sobre `surface`: 1,56:1 (claro) e 1,50:1 (escuro).
  - Dentro de áreas destacadas: 1,33:1 e 1,22:1. Sobre `accentSoft` no escuro: **1,01:1**, ou seja, a linha some.
  - Destaques de linha, coluna e bloco contra `surface`: 1,18:1 e 1,22:1.
  - Destaque de número igual (RF07a): 1,24:1 e 1,48:1.
  - A borda de seleção no escuro (`ink` sobre `selectedCell`) tem 1,60:1, mas o preenchimento da célula selecionada tem 10,2:1 contra `surface`, então a seleção continua visível.
- **Isento:** controles desabilitados (2,2:1 e 2,9:1) e o tabuleiro esmaecido da pausa (25%, intencional pela PRD).
- **Correção:** escurecer a linha fina do tabuleiro (#8C8275 dá 3,56:1 sobre `surface` no claro; #7A6F62 dá 3,74:1 no escuro) ou aceitar como decorativo e registrar a decisão. Para RF07a, somar um indicador além da cor, como peso maior nos dígitos iguais.

### QA-13: Papéis e cabeçalhos ausentes. Baixa, comprovado.
- **Onde:** `home_screen.dart:223-225` (níveis com `InkWell` puro), títulos das telas (`buttons.dart:108-131`, `TopBar`) e `completion_screen.dart:64-86`.
- **Obtido:**
  - Os nós dos níveis têm `actions:[tap,focus]` sem `isButton`. O TalkBack lê "Fácil" sem dizer "botão" (inferido a partir das flags).
  - Os títulos "Médio", "Sudoku" e "Partida concluída" não têm `isHeader`, então a navegação por títulos não funciona.
  - O tempo da conclusão é lido como "05:23", sem rótulo do tipo "Tempo: 5 minutos e 23 segundos".
- **Correção:** `Semantics(button: true)` nos níveis, `header: true` nos títulos e rótulo por extenso no tempo.

### QA-14: O destaque fica no número apagado. Baixa, comprovado.
- **Onde:** `game_controller.dart:172-178` (`erase`); `undo` e `redo` também não recalculam `highlightNumber`.
- **Passos:** pôr 4 em L1C3 e apagar.
- **Obtido:** `highlight=4` com a célula vazia. Os outros 4 continuam destacados, o que não condiz com a célula selecionada.
- **Correção:** depois de `erase`, `undo` e `redo`, recalcular `highlightNumber` a partir da célula selecionada.

### QA-15: Falha de geração na conclusão e geração sem indicador. Baixa, inferido.
- **Onde:** `completion_screen.dart:47` (SnackBar sem `SnackBarAction`, diferente de `home_screen.dart:49-56`) e `home_screen.dart:41,225` (`_starting` só desabilita os botões).
- **Obtido:** na conclusão, a falha não oferece "Tentar de novo", ao contrário da tela inicial. Durante a geração não há indicador nem anúncio de "gerando". Com o TalkBack, os níveis só ficam desabilitados, em silêncio.
- **Correção:** a mesma SnackBar com ação nas duas telas e um `CircularProgressIndicator` com rótulo se a geração passar de ~300 ms.

**Dá para jogar sem enxergar?** Tecnicamente sim: todas as células podem ser lidas e acionadas, e o teclado tem rótulos. Na prática não. Cada jogada exige voltar ao tabuleiro para saber o resultado (QA-01), não há navegação por linha ou bloco (os 81 nós formam uma lista plana, sem papel de grade nem ações personalizadas como "definir valor"), o modo lápis não é anunciado (QA-05) e a dica muda células em silêncio (QA-02).

## Matriz rápida dos critérios de aceite

| Critério (PRD) | Resultado | Evidência |
|---|---|---|
| Abrir o app mostra direto a escolha de dificuldade | Passa | `home_screen_test`; tela inicial nos probes (os quatro níveis no primeiro quadro) |
| Cada nível gera puzzle de solução única, e os níveis diferem | Passa (no PC) | Reexecutei: motor com 38 testes verdes (`generator_test`) e `engine_puzzle_generator_test` na suíte do app; D16–D18 |
| Número definitivo não pode ser apagado; lápis pode | Passa, na leitura da D74 (pista não se apaga) | `game_screen_test` "pista não muda"; QA-09 mostra que um arquivo adulterado viola a premissa |
| Selecionar um número destaca todas as ocorrências | Passa | Capturas `*_05_*`. Ressalvas: não exposto ao TalkBack; contraste 1,24:1 (QA-12); destaque fica depois de apagar (QA-14) |
| Tecla some com nove acertos e volta ao apagar | Passa | `game_screen_test`; o espaço fica vazio, sem nó fantasma |
| Dicas sem limite | Passa | `completion_flow_test`; probe com dicas até concluir e com o tabuleiro cheio de erros |
| A partida sobrevive a fechar e reabrir | Passa, com ressalvas | Salva ao ocultar e reabre pausada (`game_screen_test`). Ressalvas: QA-07, QA-09 e a corrida já conhecida |
| Funciona sem internet | Não verificável aqui | Sem aparelho. Manifesto sem `INTERNET` (D06) e nenhum código de rede |
| Nenhum anúncio, cadastro ou compra | Passa | Revisão do código e das telas |
| Abre em pt em celular pt e em en nos demais, com troca nas configurações | Passa | `resolveLocale` e testes; troca durante a partida atualiza também os rótulos das células (probe) |
| APK instala em Android 8+ | Não verificável aqui | `minSdk 26`; sem aparelho nem emulador |

## Não pude verificar

- **Comportamento real do TalkBack**: o que ele lê ao trocar de rota sem `namesRoute`, para onde vai o foco quando o botão de pausa some, e a fala exata das flags. Inferi a partir da árvore de semântica.
- **Morte do processo** sem passar por `onHide` (OOM, crash) nos 400 ms do agrupamento de salvamentos. Por leitura, a última jogada se perde. Rotação: travada em retrato no manifesto (D08), não testada em aparelho.
- **Desempenho no aparelho** (RNF05), **fontes de fabricante** e **tamanho de exibição** (o *display size* do Android, além da fonte).
- **Contraste com antisserrilhado real** dos dígitos desenhados no Canvas; calculei pelas cores nominais.
- **Gravação concorrente** em `file_game_repository.dart`: fora do escopo, conforme o pedido.
