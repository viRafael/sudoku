# Avaliação: designer profissional

O app é coerente, contido e fiel ao espírito do sistema de design: paleta quente e neutra, um único accent, tabuleiro limpo e sem ruído de gamificação. Dois defeitos objetivos derrubam a nota. Na tela de Configurações, os switches e valores ficam no meio da linha, e isso aparece em todas as capturas 09. No tema escuro, um número errado na célula selecionada tem contraste de 1,43:1. Fora isso, há problemas de hierarquia e de estado: pistas e números do jogador não se distinguem, não existe estado de carregamento, o tema escuro tem a elevação invertida e há espaço morto na tela de jogo. **Nota geral: 7/10**, que sobe para 8,5 com DS-01 a DS-06 corrigidos.

Fontes: as 43 capturas em `tool/screenshots/out/` (quatro combinações de idioma e tema), o código em `lib/presentation/`, os ARB, e o canvas e os tokens do artifact (consegui abrir `Main`, `Pausa`, `Configuracoes`, `Conclusao` e `Descartar`, além de `tokens.json` e do README do sistema de design).

## O que funciona bem

- **Tokens centralizados** (`sudoku_tokens.dart`) e fiéis ao `tokens.json`: as 12 cores dos dois temas batem uma a uma. O `ThemeExtension` é o caminho certo.
- **O erro não depende só de cor** (peso 700 e sublinhado, `board_painter.dart:138-143`), como pede o README.
- **D48** (texto escuro sobre `selected-cell` também no tema escuro) está correta: dá 9,9:1.
- **Rascunho em minigrade 3×3** (`board_painter.dart:156-164`) é melhor que o "2 7" corrido do canvas, porque o número fica sempre na mesma posição.
- **D52** (a tecla some e o espaço fica) e **D42** (Refazer na barra) são boas decisões. O estado desabilitado do Refazer é claro.
- O **modo lápis ativo** em pílula `ink` (captura 06) tem affordance forte nos dois temas.
- O **teclado e o "Retomar"** ficam no terço inferior, na zona do polegar. Todos os alvos têm pelo menos 48 px, exceto o segmentado de tema (DS-14).
- Os **textos pt e en** cabem sem truncar a 1×, e o card "Continuar" empilha bem a 2× (captura 12).

## Problemas

### DS-01. Configurações: switches e valores no meio da linha. Severidade: Alta
- **Onde:** `settings_screen.dart:219-226`, nas capturas `*_09_configuracoes.png` (as quatro). Em en, "English >" fica em x≈203–270, e não encostado à direita.
- **O que acontece:** o rótulo está em `Expanded` e o trailing em `Flexible`, ambos com flex 1. Cada um recebe metade dos 294 px úteis. O switch começa em x≈207 e sobra cerca de 100 px vazios à direita. O rótulo "Ocultar números completos no teclado" quebra em 3 linhas sem necessidade.
- **Por que importa:** quebra o alinhamento vertical que organiza uma lista de ajustes e difere do canvas (`justify-content: space-between`). É o defeito visual mais evidente do app.
- **Correção:** trocar `Flexible(child: trailing)` por `trailing` direto (o `Switch` tem largura intrínseca de 52). No `_Value`, envolver o texto em `ConstrainedBox(maxWidth: 180)` com o ellipsis que já existe. Resultado esperado: switch com a borda direita em x=358, e o rótulo longo em 2 linhas (ou 1, se couber).

### DS-02. Tema escuro: número errado na célula selecionada com 1,43:1. Severidade: Alta
- **Onde:** `board_painter.dart:130-132`. O erro tem prioridade sobre a seleção.
- **O que acontece:** depois de digitar, a célula continua selecionada. Por isso, o momento em que o erro aparece é justamente sobre `selected-cell`. No escuro, fica `#FF7A50` sobre `#D8BE8A`, com **1,43:1**. No claro fica `#C2310A` sobre `#D8BE8A`, com 3,12:1. Como o número tem 28 px e peso 700 (texto grande, limite de 3:1), o claro passa raspando e só o escuro reprova.
- **Correção:** na célula selecionada, usar o token novo `errorOnSelected = #8F2200` nos dois temas (4,86:1 sobre `#D8BE8A`), mantendo peso 700 e sublinhado. A alternativa mais simples é usar `onSelectedCell` e confiar só no sublinhado, mas isso perde o sinal de cor no instante do erro. Vale estender o teste de contraste citado em D48 para esse par.

### DS-03. Pistas e números do jogador não se distinguem. Severidade: Alta
- **Onde:** `board_painter.dart:138-140` (600 contra 500, na mesma cor `ink`). Capturas 04–06: não dá para dizer quais números o jogador colocou.
- **Por que importa:** essa é a informação mais usada do tabuleiro. Ela decide o que a borracha apaga (D74): tocar na borracha sobre uma pista não faz nada, e a interface não explica por quê. Uma diferença de 100 no peso, a 28 px, é imperceptível. O próprio README pede pistas em ink e números do jogador "legíveis". O canvas faz igual, mas ali o defeito é do canvas. **Não contraria a PRD.**
- **Correção:** criar o token `ink-entry`. No claro, `#2F5D8A`: 6,5:1 sobre `surface`, 5,5:1 sobre `highlight`, 5,2:1 sobre `accent-soft` e 3,8:1 sobre `selected-cell` (passa como texto grande). No escuro, `#9CC3E8`: 10:1, 8,1:1 e 6,7:1. Na célula selecionada, usar `#2F5D8A` nos dois temas. As pistas ficam em `ink` com peso 600, e os números do jogador passam a peso 500 em `ink-entry`. Se o dono preferir não introduzir um azul, a segunda opção é `ink-muted` com peso 500 (6,9:1 no claro e 4,07:1 sobre a selecionada).

### DS-04. Sem estado de carregamento ao escolher o nível. Severidade: Média
- **Onde:** `home_screen.dart:41-44` e `:225`. Enquanto `_starting` é verdadeiro, as linhas só ficam com `onTap: null`, sem nenhuma mudança visual. O mesmo vale para "Nova partida" em `completion_screen.dart:95`.
- **Por que importa:** a PRD cita como risco a geração lenta no Especialista. Sem retorno visual, o toque parece perdido e o usuário toca de novo ou sai.
- **Correção:** na linha tocada, trocar o chevron por um `CircularProgressIndicator` de 20 px com traço de 2 px em `ink-muted`, e deixar as outras linhas com 50% de opacidade. No botão primário, mostrar o spinner de 18 px em `on-accent` no lugar do rótulo. Mostrar o spinner só depois de 150 ms, para que gerações rápidas não pisquem.

### DS-05. Falha na geração: retorno inconsistente e transitório. Severidade: Média
- **Onde:** `home_screen.dart:49-57` tem "Tentar de novo". `completion_screen.dart:46-47` mostra o mesmo snackbar **sem** ação. Captura 11.
- **Correção:** usar o mesmo snackbar com "Tentar de novo" na conclusão, com `duration: 8s` (o padrão de 4 s é curto para um erro com ação). Os textos: "Não foi possível criar a partida." e "Couldn't create the game." ("puzzle" é anglicismo em pt, e o resto do app diz "partida").

### DS-06. Tema escuro: a elevação está invertida (D46). Severidade: Média
- **Onde:** `app_theme.dart:210` (fundo `surfaceRaised`) e cards, tabuleiro, teclado e diálogos em `surface`. Capturas `pt_dark_02`, `pt_dark_03` e `*_dark_05`.
- **O que acontece:** no escuro, os cards em `#161412` ficam **mais escuros** que o fundo `#201D1A` (1,10:1), então parecem afundados. O diálogo de descarte (`discard_dialog.dart:129`) quase se confunde com o fundo escurecido. As teclas do teclado têm contorno quase invisível. No claro a inversão funciona, porque card claro sobre fundo creme parece elevado.
- **Discordo de D46 no tema escuro.** Seguir o visual aprovado faz sentido no claro, mas o canvas só tem telas claras.
- **Correção:** criar os papéis semânticos `background` e `card` por tema. No claro, `background=#F1EDE7` e `card=#FAF8F5` (como está hoje). No escuro, `background=#161412` e `card=#201D1A`, com o diálogo em `#2A2622`. Ao inverter, é preciso recalcular os destaques do tabuleiro: `highlight` passa a `#36302A`, porque `#2A2622` sobre `#201D1A` daria 1,12:1. O `ink` sobre `#36302A` fica em 11,6:1 e o `error` em 5,05:1.

### DS-07. Espaço morto de cerca de 150 px entre a barra de ações e o teclado. Severidade: Média
- **Onde:** `game_screen.dart:150-206`. O tabuleiro e a barra ficam no topo, e a sobra vai inteira para o vão antes do teclado (capturas 04–06, de y≈550 a 708).
- **Por que importa:** num celular de 6", a barra em y≈525 já exige esticar o polegar. Ao mesmo tempo, as teclas têm só 52 px de altura e sobra espaço. A tela parece "quebrada no meio". O canvas tem o mesmo vão (`margin-top: auto`), então aqui proponho um desvio do canvas.
- **Correção:** levar a barra de ações para logo acima do teclado (com gap de 12) e centralizar o tabuleiro verticalmente no espaço restante. Usar até 16 px da sobra para subir a altura das teclas de 52 para 56–60. Assim, todos os controles de entrada ficam no terço inferior, em y>600.

### DS-08. Pausa: "Partida pausada" sobre os números. Severidade: Média
- **Onde:** `game_screen.dart:260-271`, capturas `*_07_pausa`. O texto colide com os dígitos "8" e "3" da linha 5.
- **Concordo com D44** (sem desfoque, como manda a PRD), mas o canvas usava uma névoa para dar legibilidade ao texto e ela se perdeu.
- **Correção:** pôr o rótulo numa pílula com `surface`, raio 12, padding 16×8 e sombra leve (`0 2 8 #1A171426`). A alternativa é aplicar sobre o tabuleiro uma camada de `surfaceRaised` com alfa 0,5 em vez de `Opacity` 0,25. Tirar o destaque da seleção durante a pausa: a célula selecionada continua dourada na captura 07, o que é ruído.

### DS-09. Fonte 2×: a barra de ações trunca e o teclado não segue D75. Severidade: Média
- **Onde:** captura `pt_light_13`: "Desf…" e "Refa…". `game_toolbar.dart:224-232` e `number_pad.dart:42-46`.
- **O que acontece:** D75 diz que o teclado usa tamanho fixo, mas os dígitos de 24 px escalam (na captura chegam a cerca de 40 px e encostam nas bordas das teclas de 52). Os rótulos de 13 px da barra escalam até truncar, enquanto os ícones ficam em 20 px.
- **Correção:** aplicar `MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3)` na barra (13×1,3 ≈ 17 px cabe em cerca de 83 px) e no teclado (24×1,3 ≈ 31 px em 52). Isso alinha o código a D75 e evita truncar verbos de ação.

### DS-10. O contador de erros denuncia o erro com o destaque desligado. Severidade: Média
- **Onde:** `game_screen.dart:140-143` e `:216-248`. "Erros 1" fica vermelho e aumenta na hora, mesmo com "Destacar erros" desligado (D73).
- **Por que importa:** quem desliga o destaque quer descobrir o erro sozinho. O contador vermelho, que sobe no toque, entrega exatamente qual jogada estava errada. O README do sistema de design diz que "nada indica erro" com o destaque desligado.
- **Correção:** com `highlightErrors == false`, esconder o contador no jogo e mostrar o total só na conclusão (já está na legenda). O mínimo aceitável é manter o número em `ink-muted`, sem vermelho.

### DS-11. Tipografia fora da escala de tokens. Severidade: Baixa
- **Onde:** são 18/600 em `buttons.dart:366` e `home_screen.dart:84,112`; 15 em `buttons.dart:384`, `settings_screen.dart:251,339` e `discard_dialog.dart:138`; 24/500 em `number_pad.dart:43`; 13/500 em `game_toolbar.dart:229`; e 28 e 56 em `completion_screen.dart:68,78`. Tudo com `TextStyle` solto.
- **O que acontece:** o `tokens.json` define o botão com 16 px, mas o canvas e o código usam 15. São 6 tamanhos sem token.
- **Correção:** acrescentar aos tokens `title-sm` (18/24/600), `display` (28/36/600), `timer-lg` (56/64/600, tabular), `key` (24/28/500) e `label` (13/16/500). Corrigir `button` para 15/20/600 no `tokens.json`, já que é o valor de fato aprovado nas telas, e remover o `copyWith(fontSize: 15)`.

### DS-12. Destaque de linha, coluna e bloco quase invisível. Severidade: Baixa
- **Onde:** `highlight #EBE5DC` sobre `#FAF8F5` dá 1,18:1, e no escuro `#2A2622` sobre `#161412` dá 1,22:1. Capturas 05 e 06: no claro, a coluna destacada mal aparece ao sol.
- **Correção:** no claro, usar `#E3DACB` (1,31:1, com `ink` a 12,9:1 e `error` a 4,06:1). No escuro, usar `#332E29` (1,37:1), ou `#36302A` se DS-06 for adotado.

### DS-13. Menu ⋯ com um único item. Severidade: Baixa
- **Onde:** `game_screen.dart:277-298`. São dois toques para chegar às Configurações. `more_horiz` é idioma do iOS (no Material é `more_vert`), e o mesmo vale para `arrow_back_ios_new` (o padrão Android é `arrow_back`).
- **Correção:** trocar o menu por `IconAction(Icons.settings_outlined)`, o mesmo ícone da tela inicial (RNF09, poucos toques). Usar `Icons.arrow_back` nas três telas.

### DS-14. Segmentado de tema com 40 px de altura. Severidade: Baixa
- **Onde:** `settings_screen.dart:334`. O README pede pelo menos 48 px.
- **Correção:** `height: 44` dentro do container de padding 4 dá 52 de área visual. Ou manter 40 e estender a área de toque com `MaterialTapTargetSize.padded`. Usar `SudokuTokens.space1` no `padding` e um raio derivado (`radiusMd - 4`) em vez do 8 literal.

### DS-15. Descartar com a mesma cor de Continuar. Severidade: Baixa
- **Onde:** `discard_dialog.dart:146-150` e captura 03. A ação destrutiva usa o mesmo `accent` do caminho feliz, e o diálogo aparece sobre um "Continuar" também laranja.
- **Correção:** como o diálogo responde a um pedido explícito, aceito o accent, mas mudaria o texto do botão para indicar o resultado: "Descartar e começar" / "Discard and start". Ver também DS-16.

### DS-16. Microcopy. Severidade: Baixa
- `discardBody` (pt): "A partida Médio" tem concordância estranha. Proposta: "A partida no nível Médio, com 04:12 de jogo, será apagada." Em en: "Your Medium game (04:12) will be deleted."
- `feedback` (pt) "Feedback" é anglicismo. Proposta: "Vibração e som".
- `languageSystem` "Idioma do celular" não combina com `themeSystem` "Sistema". Proposta: "Do celular" nos dois, ou "Sistema" nos dois. Em en: "System default".
- `completionCaption` "Tempo · Fácil · Erros: 0" mistura o rótulo do tempo com metadados. Proposta: "Fácil · 0 erros", com plural (há `mistakesLabel` pronto), e o rótulo "Tempo" como overline acima do número.
- `backToHome` (en): "Back to home" soa traduzido. Proposta: "Home" ou "Back to start".
- A terminologia não é única: a interface diz "Lápis", a acessibilidade diz "rascunho" (`cellNotes`) e a PRD usa os dois. Proposta: "Lápis" na interface e "anotações" na acessibilidade ("notes", que já está certo em en).
- A tela inicial perde o subtítulo "Escolha um nível para começar" quando há partida salva (`home_screen.dart:119`), e o título "Dificuldade" fica sem contexto. Proposta: com partida salva, usar "Nova partida" como título da seção.

### DS-17. Tela inicial concentrada no topo. Severidade: Baixa
- **Onde:** capturas 01 e 02. Os níveis ficam entre y=140 e 440, e a metade de baixo está vazia. Num 6", "Especialista" ainda é alcançável, mas não confortável com uma mão.
- **Correção:** ancorar o bloco de níveis embaixo (Column com `Spacer` acima, ou `MainAxisAlignment.end`) e deixar o logo ou título no topo. O card "Continuar" fica logo acima dos níveis, que também é a zona do polegar. Isso não contraria a PRD, que não fixa posição.

## Ideias para depois da v1

- Ao selecionar um número, destacar também as anotações de lápis com esse número (círculo `accent-soft` atrás do dígito pequeno).
- Destacar os conflitos com o número errado (as células da mesma linha, coluna ou bloco que repetem o valor) com contorno `error` de 1 px.
- Mostrar no teclado quantas vezes cada número ainda falta (contador de 10 px no canto da tecla), como alternativa a esconder a tecla.
- Na conclusão, mostrar o tabuleiro resolvido em miniatura (sem festa, coerente com "sem gamificação").
- Animar a entrada do número (escala de 0,9 para 1 em 120 ms) e a seleção, respeitando `MediaQuery.disableAnimations`.
- Cores dinâmicas do Material You como opção. Exige revisar todos os pares de contraste.

## Não pude verificar

- **Uso real em aparelho:** dpr de 2,6–3, fonte do fabricante, ergonomia de verdade num 6" e brilho ao sol. As capturas são 390×844 com dpr 1.
- **Texto do snackbar de falha (captura 11):** aparece como blocos brancos. Parece artefato da captura, porque `snackBarTheme.contentTextStyle` (`app_theme.dart:233`) usa `SudokuTokens.body` sem `fontFamily` e cai na fonte de teste. No aparelho deve renderizar. Mesmo assim, recomendo derivar de `textTheme.bodyMedium` para herdar a família.
- **Estados não capturados:** dica aplicada, tecla escondida (D52), tema "Sistema", menu ⋯ aberto, cronômetro desligado e leitura com TalkBack.
- **Vibração e som (D57):** dependem de aparelho.
- **Telas do canvas que não li:** `Inicio`, `Inicio-sem-partida` e `Inicio-modos`. A fidelidade da tela inicial foi julgada pelos tokens e pelo padrão das outras telas.
