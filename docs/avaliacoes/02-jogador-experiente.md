# Avaliação: jogador experiente

Visão de quem resolve Difícil/Especialista todo dia. O app é limpo, rápido de abrir, honesto (sem anúncio, dica sem limite) e os fluxos básicos são corretos. O que falta está onde o jogador avançado passa o tempo: **o lápis não limpa os candidatos dos vizinhos**, os destaques não ajudam na varredura e **os nomes dos níveis prometem mais do que entregam** (Médio joga igual ao Fácil, Difícil é quase sempre um Médio com menos pistas, e Especialista vai de "um pointing" a "além do X-Wing"). Para jogar Fácil/Médio de vez em quando, serve. Para uso diário em Especialista, eu voltaria para o app antigo, apesar dos anúncios.
**Nota geral: 6/10** (a experiência é 8; o lápis e a honestidade dos níveis puxam a nota para baixo).

Método: li o código de regras e entrada, vi as capturas em `tool/screenshots/out/` e gerei 300 puzzles por nível (sementes 1000–1299, `Generator` com os perfis de `difficulty.dart`). Classifiquei cada puzzle com um resolvedor "humano" escrito para o teste, que usa singles, locked candidates (pointing/claiming), pares e trios nus e ocultos, X-Wing, Swordfish e XY-Wing. O teste temporário foi apagado.

| Nível | Pistas | Só varredura (hidden singles) | Só singles | Precisa de locked até X-Wing | Precisa de Swordfish/XY-Wing | Fica sem solução com as técnicas acima | Vazias / candidatos iniciais |
|---|---|---|---|---|---|---|---|
| Fácil | 36–40 | 300/300 | 100% | — | — | — | 43 / 111 |
| Médio | 32–35 | 292/300 | 100% | — | — | — | 48 / 143 |
| Difícil | 28–31 | 200/300 | 79% | 7% | 4% | **10%** | 52 / 175 |
| Especialista | 22–27 | 0/300 | 0% | 32% | 11% | **58%** | 56 / 212 |

Singles disponíveis logo de início (contagem aproximada): Fácil ~21, Médio ~14, Difícil ~10, Especialista ~6.

## O que funciona bem

- Abre direto nos níveis, e "Continuar" fica em destaque (`pt_light_02_inicio_com_partida.png`). Gerar um puzzle é instantâneo (D19).
- Desfazer e refazer não têm limite e continuam valendo depois de fechar o app (D37). A dica pode ser desfeita (D26).
- O cronômetro é justo: pausa ao sair do app, e a partida volta pausada até eu tocar em "Retomar" (D55). Abrir as configurações também pausa (D56).
- Tocar duas vezes o mesmo número não conta erro de novo (D24). Trocar um número errado por outro errado conta outro erro (D25), o que é coerente.
- O erro não depende só da cor: aparece em negrito e sublinhado (`pt_light_05`, o 5 em L1C4).
- O teclado não muda de lugar quando uma tecla some (D52). As áreas de toque são grandes.
- Todo puzzle tem solução única, e Fácil/Médio nunca exigem chute.

## Problemas

**JE-01 · Alta · Colocar um número não remove o candidato dos vizinhos**
- Onde: `lib/domain/usecases/place_number.dart:16` e `request_hint.dart:33-35`. Os dois chamam `cell.withValue`, que limpa só a própria célula (`cell.dart:42`).
- O que acontece: coloco o 7 em L3C5 e os "7" a lápis continuam na linha 3, na coluna 5 e no bloco. A dica tem o mesmo efeito.
- Por que atrapalha: em Especialista anoto cerca de 56 células e 212 candidatos, ou seja, uns 270 toques só para montar o rascunho. Depois, cada número colocado deixa de 3 a 8 candidatos obsoletos, e eu preciso trocar para lápis, tocar a célula e tocar o número de novo, um por um. Pior: um candidato velho esquecido leva a deduções erradas (um X-Wing falso). Todo app que já usei faz essa limpeza.
- Sugestão: em `PlaceNumber` e `RequestHint`, remover o bit do valor de todas as células da mesma linha, coluna e bloco (`Board.sharesUnit`) **no mesmo snapshot** do desfazer, para que um único Desfazer traga tudo de volta. Se quiser, deixar isso como uma configuração ligada por padrão. Não contraria a PRD.

**JE-02 · Alta · "Difícil" não é honesto: quase sempre é um Médio com menos pistas**
- Onde: `lib/domain/entities/difficulty.dart:23` (`techniques: RequiredTechniques.any`). O `Rater` só sabe dizer "dá para resolver com singles" ou "não dá" (`packages/sudoku_engine/lib/src/rater.dart:16`).
- O que acontece: na amostra, 79% dos Difíceis se resolvem só com singles, e 200 de 300 só com varredura, sem nenhum lápis. Ao mesmo tempo, 10% passam de Swordfish e XY-Wing, ficando mais difíceis que boa parte dos Especialistas.
- Por que atrapalha: escolho Difícil para treinar pares e pointing e recebo um puzzle de singles. Às vezes recebo um que me trava no meio. O critério de aceite da PRD ("os quatro níveis diferem em dificuldade") vale só na média, não em cada partida.
- Sugestão: dar ao rater uma escada de técnicas (singles → locked → pares/trios → X-Wing...) e definir cada nível pela **técnica mais difícil exigida**. Por exemplo: Difícil exige ao menos locked candidates ou pares e no máximo X-Wing. Isso está de acordo com a PRD ("técnicas necessárias").

**JE-03 · Alta · Especialista varia demais**
- Onde: o mesmo rater. `beyondSingles` (`difficulty.dart:24-28`) só garante "mais que singles" e não tem limite superior.
- O que acontece: 19% dos Especialistas precisam só de um locked candidate e depois saem com singles. Do outro lado, 58% não se resolvem com singles + locked + pares/trios + X-Wing + Swordfish + XY-Wing e travam com cerca de 38 células vazias. Esses provavelmente pedem coloring, cadeias ou técnicas de unicidade (meu resolvedor não testa essas técnicas; veja "Não pude verificar").
- Por que atrapalha: o tempo de uma partida pode ser 8 min ou 60 min sem aviso. Para quem joga "um Especialista por dia", essa variância tira o sentido de comparar tempos. Para quem parou no X-Wing, mais da metade dos puzzles exige chutar.
- Sugestão: definir um teto (por exemplo, nada além de XY-Wing/Swordfish no Especialista) e um piso (pelo menos pares ou X-Wing), e descartar o que sair da faixa. A geração custa ~1 ms (D19), então há folga para gerar de novo.

**JE-04 · Média · Médio e Fácil jogam igual**
- Onde: `difficulty.dart:17-22`. Os dois são `singlesOnly` e diferem só em 4 pistas.
- O que acontece: 292 de 300 Médios se resolvem só com varredura. A única diferença real é haver ~14 singles disponíveis no início em vez de ~21.
- Por que atrapalha: para um iniciante isso pode até funcionar. Para mim, os dois níveis são o mesmo aquecimento de 3–5 min.
- Sugestão: no Médio, exigir pelo menos um naked single que **não** apareça por varredura simples, ou um locked candidate. Assim a escada fica Fácil (varredura) → Médio (candidatos/pointing) → Difícil (pares, X-Wing) → Especialista (asas e peixes).

**JE-05 · Média · Tocar numa célula vazia apaga o destaque do número**
- Onde: `lib/presentation/controllers/game_controller.dart:148-151` (`highlightNumber: value == 0 ? null : value`).
- O que acontece: toco a tecla 5 sem seleção e os 5 se acendem (D51). Quando toco a célula onde acho que o 5 vai, o destaque some.
- Por que atrapalha: o cross-hatching (ver onde o 5 ainda cabe) é a técnica mais usada, e o destaque desaparece justamente na hora de confirmar.
- Sugestão: ao tocar uma célula vazia, manter o `highlightNumber` atual. Só trocar o destaque quando a célula tocada tiver número.

**JE-06 · Média · Candidatos a lápis não acompanham o destaque de número**
- Onde: `lib/presentation/widgets/board_painter.dart:154`. Os candidatos são sempre pintados em `inkMuted`, e `_backgroundFor` (`:88`) olha só para `value`.
- O que acontece: em `pt_light_05_jogo_celula_selecionada.png` o 4 está selecionado e os 4 colocados estão destacados, mas o candidato 4 em L2C3 continua cinza e miúdo (fonte ≤ 11, `:153`).
- Por que atrapalha: achar X-Wing, pares e pointing depende de ver, de uma vez, onde cada candidato aparece no tabuleiro.
- Sugestão: com um número destacado, desenhar esse candidato em `accent`/negrito (ou com um círculo de fundo) em todas as células.

**JE-07 · Média · Só existe entrada célula → número; trocar de modo custa toques e é fácil de esquecer**
- Onde: `game_controller.dart:161-163` (tecla sem seleção só destaca, D51) e `number_pad.dart` (o teclado é igual nos dois modos).
- O que acontece: cada número custa 2 toques, e cada candidato custa 2 (célula + número) mais as trocas de modo. Não há toque longo para anotar. Em `pt_light_06_jogo_modo_lapis.png`, o único sinal do modo lápis é o botão "Lápis" escuro. As teclas não mudam.
- Por que atrapalha: no fim de um Especialista eu coloco o mesmo dígito em 4–5 células. Com entrada número → células, seria 1 toque por célula. Já coloquei número definitivo achando que estava no lápis, e isso conta erro.
- Sugestão: (a) no modo lápis, mostrar as teclas com o número pequeno no canto (como um candidato) ou com outra cor; (b) toque longo numa tecla = anotar, sem trocar de modo; (c) opcionalmente, um modo "número fixo" (toco e seguro a tecla, depois toco as células). O item (c) reverte a D51 por opção do jogador, sem contrariar a PRD.

**JE-08 · Média · Desligar "Destacar erros" não esconde os erros**
- Onde: `game_controller.dart:168` chama `feedback.mistake` sempre, e `feedback_service.dart:17-19` faz vibração forte e alerta sonoro. Além disso, o contador fica vermelho na hora (`game_screen.dart:140`, `pt_light_05`: "Erros 1"). O teclado também "fala": a tecla só some com nove números **corretos** (`game_session.dart:85`), então se a nona tecla não some, há um erro.
- O que acontece: com o destaque desligado, continuo sabendo na hora que errei.
- Por que atrapalha: quem joga Especialista quer descobrir a contradição sozinho. Hoje não existe um jeito de jogar sem verificação automática.
- Sugestão (dentro da PRD): com o destaque desligado, não vibrar nem tocar som no erro. Isso **contraria a PRD em parte** (RF10 manda "avisar cada erro"), então é decisão do dono. Também **contraria a PRD**: esconder o contador durante a partida e mostrá-lo só na conclusão (a PRD deixa o contador em aberto, "Pendências").

**JE-09 · Média · Pista e número do jogador quase iguais**
- Onde: `board_painter.dart:139` (peso 600 para pista, 500 para o jogador, mesma cor, D49).
- O que acontece: em `pt_light_06` não consigo dizer, olhando, se o 1 em L2C4 ou o 4 em L8C4 é pista ou jogada minha.
- Por que atrapalha: na hora de revisar uma contradição, preciso saber em quais números posso confiar (pistas) e quais posso ter errado.
- Sugestão: números do jogador na cor de destaque (o azul/tinta secundária dos apps clássicos) ou em `inkMuted` mais forte. Não contraria a PRD; contraria só o design (D49).

**JE-10 · Baixa · Dica sem seleção revela "a primeira célula em ordem de leitura"**
- Onde: `request_hint.dart:28-30, 43-48` (D27).
- O que acontece: a dica cai em L1C1, L1C2... e não na célula que dá para deduzir agora. Muitas vezes revela uma célula que só sairia no fim.
- Por que atrapalha: travado no Especialista, quero saber "onde está o próximo passo", não um valor qualquer. A ordem de leitura revela mais do que eu pedi e não ensina nada.
- Sugestão: sem seleção, revelar uma célula que seja single naquele momento, usando o próprio rater. Se não houver nenhuma, aí sim usar a ordem de leitura. Não contraria a PRD (RF08 só exige revelar um valor).

**JE-11 · Baixa · Conclusão não registra dicas**
- Onde: `completion_screen.dart:87` mostra tempo, nível e erros. `GameSession` não conta dicas.
- O que acontece: uma partida com 20 dicas aparece igual a uma limpa (`pt_light_08_conclusao.png`).
- Sugestão: contar as dicas (dica desfeita continua contando, como os erros) e mostrar "Dicas: N" ao lado de "Erros". É informativo, como o RF14 já trata os erros, e não vira pontuação.

**JE-12 · Baixa · Desfazer não move a seleção para a célula afetada**
- Onde: `undo_move.dart`/`redo_move.dart` trocam só o tabuleiro. `game_controller.dart:180-182` não mexe em `selected`.
- O que acontece: ao desfazer uma jogada feita do outro lado do tabuleiro, preciso procurar o que mudou.
- Sugestão: comparar o tabuleiro antes e depois e selecionar a célula que mudou (ou a primeira delas).

**JE-13 · Baixa · Tabuleiro legível na pausa**
- Onde: `game_screen.dart:251-275` (opacidade de 25%, D44). Em `pt_light_07_pausa.png` todos os números aparecem.
- Por que atrapalha: dá para pausar e estudar o tabuleiro com o tempo parado, e aí o tempo final deixa de dizer alguma coisa.
- Sugestão: ocultar ou desfocar o tabuleiro na pausa. **Contraria a PRD** ("esmaecido, sem ser ocultado").

**JE-14 · Baixa · Espaço morto entre a barra de ações e o teclado**
- Onde: `pt_light_05/06`, uns 170 px vazios entre "Dica" e as teclas. O tabuleiro já ocupa a largura toda.
- Por que atrapalha: o polegar viaja mais entre a célula e a tecla. Em sessões longas isso cansa.
- Sugestão: colocar o teclado logo abaixo da barra de ações (ou a barra logo acima do teclado), deixando o espaço livre embaixo.

**JE-15 · Baixa · O lápis em célula com número errado não faz nada, sem aviso**
- Onde: `toggle_note.dart:14` (D23).
- O que acontece: no modo lápis, toco um número numa célula com um número (errado) e nada acontece.
- Sugestão: dar algum retorno (vibração curta ou a célula piscando), ou deixar o lápis substituir um número **errado**. Em número correto, manter o bloqueio.

## Ideias para depois da v1

- **Preencher todos os candidatos** com um botão, ou "rascunho automático" como opção. Não está na PRD. É o que mais economiza toques (cerca de 270 em Especialista).
- Contador de quantos números ainda faltam em cada tecla (o "9 − colocados"), além de esconder a tecla.
- Dica em dois passos: primeiro o nome da técnica e a região ("há um pointing no bloco 4"), depois o valor. Contraria a definição atual de RF08 só se substituir a dica de valor. Como opção extra, não contraria.
- Rótulo de técnica por puzzle (por exemplo, "exige X-Wing") na tela de conclusão, para o jogador avançado acompanhar a evolução.
- Destaque de conflito (o mesmo número duas vezes na linha, coluna ou bloco), separado da checagem contra a solução, para quem desliga a checagem.
- Um nível acima ("Extremo") para os puzzles que hoje caem fora do teto do Especialista (JE-03). Isso muda os quatro níveis da PRD.
- Estatísticas (melhor tempo e média por nível). **Contraria a PRD** (fica fora da v1).

## Não pude verificar

- Não rodei o app: não testei o toque real, a latência de entrada, a vibração nem a ergonomia de alcançar a borracha com uma mão. Tudo o que digo sobre o toque vem do código e das capturas.
- O resolvedor do teste não tem coloring, Skyscraper, 2-String Kite, XYZ/W-Wing, Unique Rectangle, BUG nem cadeias. Os 58% (Especialista) e 10% (Difícil) "fora da escada" querem dizer "não resolvidos com singles até Swordfish/XY-Wing", **não** "exigem força bruta". Parte deles cairia com essas técnicas. O ponto sobre a variância continua valendo.
- A amostra é de 300 puzzles por nível, gerados no PC com sementes fixas. No aparelho as sementes são aleatórias, mas o perfil é o mesmo.
- Não sei como o app se comporta numa sessão muito longa (milhares de snapshots de desfazer salvos em JSON, D37), nem se o salvamento fica lento no fim de um Especialista com muito lápis.
- Não vi o comportamento do tema escuro no modo lápis com destaque, além de `pt_dark_05`. Ali, o destaque da linha e da coluna é bem discreto.
