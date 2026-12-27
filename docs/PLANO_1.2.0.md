# Plano da v1.2.0: estatísticas, desafio diário e duelo

2026-12-26 · **Aprovado**, com as decisões da seção 9 e os ajustes do Rafael já
incorporados ao texto.

Como ler as marcas:

- **[C]** conferido no código deste repositório, no SDK instalado ou na fonte citada.
- **[T]** testado num protótipo descartável, fora do repositório.
- **[S]** suposição ou estimativa. Diz em que etapa será conferida.

## 1. Resumo

1. A partida normal não muda: `saved_game.json` continua com o mesmo nome e o mesmo formato (versão 2).
2. Diário e duelo ganham arquivos próprios e um `GameController` próprio, isolado por escopo do Riverpod.
3. Estatísticas guardam só totais por nível. Um arquivo ilegível é posto de lado e não afeta as partidas.
4. O diário sai de um sorteio nosso, sem o `Random` do Dart, com tabuleiros de referência nos testes.
5. O convite do duelo tem 84 caracteres e o resultado, 36. O mesmo texto serve para o QR e para a mensagem.
6. No mesmo lugar, uma leitura mostra o resultado. A segunda é opcional e já leva a revanche.
7. O tempo do duelo vem do relógio do Android que conta desde a inicialização. Só um reinício obriga a usar a hora do celular.
8. Leitura de QR com ZXing, sem ML Kit, que envia dados de uso ao Google.
9. Bibliotecas novas: três. Permissão nova: só `CAMERA`, com câmera opcional.
10. São 15 etapas pequenas. O duelo começa pelo teste da biblioteca de QR e para para revisão antes da câmera.

## 2. O que muda no código

### Situação atual

- **[C]** `GameController` (`game_controller.dart`) guarda uma partida só. `HomeScreen`, `GameScreen`, `CompletionScreen`, `SudokuBoard`, `HintPanel` e `ElapsedText` leem `gameControllerProvider` direto.
- **[C]** `StartNewGame` grava por cima da partida salva, e `CompleteGame` apaga o arquivo. Usar o mesmo repositório para diário ou duelo apagaria a partida normal.
- **[C]** `FileGameRepository` já tem gravação atômica, fila e cópia do arquivo ilegível, mas o nome do arquivo é fixo.
- **[C]** `GameController._onHide` pausa a partida. No duelo isso não pode acontecer.
- **[C]** `SystemClock` usa `Stopwatch`, que se perde quando o app fecha. **[S]** Ele também não conta o sono profundo do aparelho.
- **[C]** `Solver.countSolutions` não tem limite de trabalho. **[T]** Um tabuleiro contraditório de 17 pistas levou 29,8 s no PC. Um convite assim travaria a validação.

### Domínio (`lib/domain`)

| Arquivo | Mudança |
|---|---|
| `entities/game_stats.dart` (novo) | Totais por nível e de duelos |
| `entities/daily_date.dart` (novo) | Data civil (ano, mês, dia), sem hora nem fuso |
| `entities/daily_progress.dart` (novo) | Níveis concluídos em cada dia |
| `entities/duel.dart` (novo) | `DuelInvite`, `DuelResult`, `DuelRecord` e a comparação |
| `entities/game_rules.dart` (novo) | O que a partida permite: pausa, dica, aviso de erro obrigatório |
| `repositories/` | `StatsRepository`, `DailyRepository`, `DuelRepository` |
| `services/` | `Today`, `BootClock`, `DailyPuzzleSource`, `DuelCodec`, `PuzzleChecker`, `QrScanner`, `TextSharer` |
| `usecases/complete_game.dart` | Registra o resultado **antes** de apagar o salvamento, com `GameStats.record` |
| `usecases/` (novos) | `OpenStats`, `OpenDailyPuzzle`, `CreateDuel`, `ReceiveDuelCode`, `StartDuel`, `GiveUpDuel`, `CreateRematch` |

### Dados (`lib/data`)

| Arquivo | Mudança |
|---|---|
| `repositories/json_file_store.dart` (novo) | Fila, gravação atômica e cópia do ilegível, extraídas de `FileGameRepository` |
| `repositories/file_game_repository.dart` | Passa a usar o arquivo acima. Aceita outro nome de arquivo, com `saved_game.json` como padrão |
| `repositories/file_{stats,daily,duel}_repository.dart` (novos) | Um arquivo e um codec cada |
| `codecs/game_session_codec.dart` | **Não muda** |
| `codecs/duel_code_codec.dart` (novo) | Convite, resultado e revanche |
| `services/engine_daily_source.dart`, `engine_puzzle_checker.dart` (novos) | Geração por data e validação, em Isolate |
| `services/android_channel.dart` (novo) | Relógio, câmera e compartilhamento |

### Motor (`packages/sudoku_engine`)

- `src/stable_random.dart` (novo): sorteio próprio que implementa `Random`.
- `generator.dart` e `solver.dart`: embaralhamento próprio, com o mesmo algoritmo de `List.shuffle` **[C]**. As partidas geradas com as sementes atuais não mudam.
- `solver.dart`: limite opcional de passos em `countSolutions`, com a resposta "não deu para conferir".

### Apresentação (`lib/presentation`) e `lib/app`

| Arquivo | Mudança |
|---|---|
| `di.dart`, `app/providers.dart`, `main.dart` | Provedores novos. O diário e o duelo só são lidos ao abrir essas telas; o cartão de um duelo em andamento é lido depois do primeiro quadro |
| `controllers/game_controller.dart` | Obedece a `GameRules`: sem pausa, sem dica |
| `controllers/{stats,daily,duel}_controller.dart` (novos) | Estado de cada tela |
| `app/router.dart` | Rotas novas. Diário e duelo ficam num `ShellRoute` com escopo próprio |
| `screens/home_screen.dart` | Dois botões e um ícone |
| `screens/game_screen.dart`, `widgets/game_toolbar.dart` | No duelo, sem pausa nem dica, com "Desistir" |
| `screens/` (novas) | Estatísticas, desafio diário, duelo, convite, contagem, resultado |
| `widgets/qr_painter.dart` (novo) | QR sempre preto sobre branco, também no tema escuro |
| `l10n/app_pt.arb`, `app_en.arb` | Todos os textos novos |

### Android, CI e documentos

- `MainActivity.kt`: um canal com `bootClock`, `hasCamera`, `scanQr` e `shareText`.
- `AndroidManifest.xml`: `CAMERA`, com `camera` e `autofocus` em `required="false"`.
- `check_official.py`: lista fechada de permissões. Qualquer outra reprova o pacote.
- `tool/e2e/upgrade.py`: atualização a partir da v1.1.0, além da v1.0.1.
- `PRD.md` e `CONTRIBUTING.md` hoje excluem estatísticas e multiplayer **[C]**. O PRD pede que o escopo mude nele antes do código, então essa é a etapa 0.
- `privacidade.*.md` diz que o app não acessa a câmera **[C]**. Precisa mudar antes do lançamento.

## 3. Formatos dos dados

### Arquivos no aparelho

| Arquivo | Conteúdo | Tamanho |
|---|---|---|
| `saved_game.json` | Partida normal, igual a hoje | igual a hoje |
| `daily/2026-12-27-hard.json` | Partida do diário em andamento, no mesmo formato | 1 a 6 KB **[S]** |
| `daily.json` | Dias concluídos | cerca de 16 bytes por dia; 6 KB por ano |
| `stats.json` | Totais | cerca de 1 KB |
| `duels.json` | Duelos e identificadores já usados | cerca de 300 bytes por duelo |
| `duel_game.json` | Tabuleiro do duelo em andamento, no mesmo formato | 1 a 6 KB **[S]** |

Todos ficam fora do backup, porque `data_extraction_rules.xml` exclui a pasta inteira **[C]**.

`stats.json`:

```json
{
  "schemaVersion": 1,
  "levels": {"hard": {"done": 12, "timed": 9, "sumMs": 8100000, "bestMs": 612000}},
  "recent": ["530070000600195000…"]
}
```

`done` conta todas as partidas concluídas. `timed`, `sumMs` e `bestMs` só olham as que não tiveram dica. O desafio diário soma no nível dele. Os totais de duelos entram na etapa 11, num campo opcional, sem mudar a versão.

`recent` guarda as pistas das 8 últimas partidas registradas. Se o app morrer entre registrar e apagar o salvamento, a mesma partida não conta duas vezes, e o arquivo da partida não precisa de campo novo.

`daily.json` (cada nível é um bit; 5 = Fácil e Difícil):

```json
{"schemaVersion": 1, "days": {"2026-12-27": 5}}
```

`duels.json`:

```json
{
  "schemaVersion": 1,
  "duels": [{
    "id": "3a9107c45e22b86d", "role": "host", "level": "hard",
    "givens": "81 dígitos", "state": "playing",
    "start": {"bootMs": 86400000, "bootCount": 41,
              "seenMs": 61000, "seenWallMs": 1798372861000},
    "mine": null, "theirs": null, "previous": null, "score": [1, 0]
  }],
  "used": ["3a9107c45e22b86d"]
}
```

Ficam os 50 duelos mais recentes. Os identificadores usados nunca são apagados.

### Códigos do duelo

Um código é `SUDOKU:` seguido de letras maiúsculas e dígitos (Base32). Não usa `_`, `*` nem `~`, que apps de mensagem tratam como formatação, e ocupa menos espaço no QR.

| Campo | Bytes | Convite | Resultado | Revanche |
|---|---|---|---|---|
| Versão do formato (4 bits) e tipo (4 bits) | 1 | sim | sim | sim |
| Nível (0 a 3, números fixos) | 1 | sim | | sim |
| Identificador do duelo, sorteado | 8 | sim | sim | sim |
| Tabuleiro: 81 dígitos como um número só | 34 | sim | | sim |
| Identificador do duelo anterior | 8 | | | sim |
| Tempo em segundos | 3 | | sim | sim, do anterior |
| Erros (até 255) | 1 | | sim | sim, do anterior |
| Marcas: quem convidou, desistiu, tempo aproximado | 1 | | sim | sim, do anterior |
| Conferência (CRC-32) | 4 | sim | sim | sim |

| Código | Bytes | Caracteres | QR (correção M) |
|---|---|---|---|
| Convite **[T]** | 48 | 84 | versão 4, 33×33 |
| Resultado **[T]** | 18 | 36 | versão 2, 25×25 |
| Revanche (calculado) | 61 | 105 | versão 5, 37×37 |

A versão do QR vem da tabela de capacidade do padrão. Falta ler um QR real num aparelho **[S]**, etapa 7.

Exemplo de convite, gerado pelo protótipo:

```text
Duelo de Sudoku, nível Difícil. Copie esta mensagem e cole no app, em Duelo.
SUDOKU:CEBDVEIHYRPCFODNAAVS7H5YEIDOBOBQBT7QPTGA4RVDF6OGUW464UO7S62ME7GZTPO3RNVVJEDOS
```

Exemplo de resultado (12:34, 2 erros):

```text
SUDOKU:CI5JCB6ELYRLQ3IAALZAEACMDCIB6
```

O texto colado não é confiável. Antes de qualquer outra coisa, o app recusa um texto com mais de 2.000 caracteres e um código com mais de 200. A mensagem de convite tem menos de 300, então sobra espaço para o que o app de mensagem acrescentar.

A solução não viaja: o app a calcula ao validar. A ordem da validação é: limitar o tamanho, achar o código no texto, conferir o CRC, a versão, o tamanho, o nível, as pistas (17 a 80, sem repetição) e a solução única, com limite de passos e em Isolate.

| Problema | Mensagem |
|---|---|
| Texto sem código, cortado ou alterado | "Não encontrei um código válido. Copie a mensagem inteira." |
| Formato mais novo | "Este código foi criado numa versão mais nova. Atualize o app." |
| Tabuleiro sem solução única | "Este convite tem um tabuleiro inválido. Peça outro." |

## 4. Telas e caminhos

### Início

```text
┌──────────────────────────────┐
│ Sudoku                [▥] [⚙]│  ▥ = Estatísticas
│ Partida em andamento         │
│ Médio · 04:12     [Continuar]│
│                              │
│ [Desafio diário]  [Duelo]    │
│ Dificuldade                  │
│ ●○○○ Fácil                 > │
│ ●●○○ Médio                 > │
│ ●●●○ Difícil               > │
│ ●●●● Especialista          > │
└──────────────────────────────┘
```

Os quatro níveis continuam a um toque. Cada botão entra junto com o seu modo, para nenhum levar a uma tela vazia. Com fonte grande, os dois botões se empilham. Um duelo em andamento aparece num segundo cartão: "Duelo em andamento · o tempo está correndo".

### Estatísticas

```text
┌──────────────────────────────┐
│ ←        Estatísticas        │
│ Fácil                        │
│   Concluídas              14 │
│   Melhor tempo         03:10 │
│   Tempo médio          05:02 │
│ Médio                        │
│   Nenhuma partida ainda      │
│ …                            │
│ Duelos                       │
│   3 vitórias · 2 derrotas    │
│   Melhor: Difícil 12:34      │
│ Os tempos contam só partidas │
│ sem dica.                    │
└──────────────────────────────┘
```

Blocos em vez de tabela: funcionam com fonte 2x e com o leitor de tela.

### Desafio diário

```text
┌──────────────────────────────┐
│ ←       Desafio diário       │
│ <     Dezembro de 2026     > │
│  D   S   T   Q   Q   S   S   │
│ 20  21  22  23  24  25  26   │
│             ✓2      ✓4       │
│ [27] 28  29  30  31          │
│                              │
│ Domingo, 27 de dezembro      │
│ Fácil           ✓ Concluído  │
│ Médio           Continuar  > │
│ Difícil                    > │
│ Especialista               > │
└──────────────────────────────┘
```

"✓2" quer dizer dois níveis concluídos. O leitor de tela diz "23 de dezembro, 2 de 4 concluídos". Dias vazios não têm marca nem texto. Dias futuros ficam desativados.

Caminho: Início > Desafio diário > nível > jogo > conclusão. O alto do jogo mostra o nível e, embaixo, "Desafio diário · 27 de dezembro". A conclusão mostra o tempo e "Voltar ao calendário".

### Duelo

```text
┌──────────────────────────────┐   ┌──────────────────────────────┐
│ ←           Duelo            │   │ ←     Convite · Difícil      │
│ Criar convite                │   │        ┌──────────┐          │
│ [Fácil]    [Médio]           │   │        │    QR    │          │
│ [Difícil]  [Especialista]    │   │        └──────────┘          │
│                              │   │ No mesmo lugar: a outra      │
│ Recebi um código             │   │ pessoa escaneia, e vocês     │
│ [Escanear]  [Colar código]   │   │ tocam em Pronto juntos.      │
│                              │   │ [Enviar código]  [Copiar]    │
│ Aguardando resultado         │   │ Dicas e pausa não valem.     │
│ Difícil · 12:34            > │   │ Só há uma tentativa. O duelo │
│                              │   │ termina sozinho 24 horas     │
│                              │   │ depois do início.            │
│                              │   │ [        Pronto        ]     │
└──────────────────────────────┘   └──────────────────────────────┘
```

Uma tela só serve para os dois casos, sem perguntar "perto ou longe?". Quem recebe vê a mesma tela, sem o QR. O tabuleiro nunca aparece antes da contagem.

```text
┌──────────────────────────────┐   ┌──────────────────────────────┐
│                              │   │ ←   Duelo · Difícil  Desistir│
│              3               │   │ 02:41               Erros 1  │
│                              │   │         [tabuleiro]          │
│     Duelo · Difícil          │   │ Desfazer   Refazer   Lápis   │
│                              │   │         [teclado]            │
└──────────────────────────────┘   └──────────────────────────────┘
```

A contagem é lida pelo leitor de tela e aparece sem animação se o sistema pedir menos movimento. "Desistir" pede confirmação. Voltar sai da tela com o aviso de que o tempo continua.

```text
Quem terminou primeiro             Quem terminou por último
┌──────────────────────────────┐   ┌──────────────────────────────┐
│           12:34              │   │        Você venceu           │
│       Difícil · 2 erros      │   │ Você          11:58 · 0 erros│
│        ┌──────────┐          │   │ Outra pessoa  12:34 · 2 erros│
│        │    QR    │          │   │ Placar 2 a 1                 │
│        └──────────┘          │   │ [Revanche]                   │
│ Mostre a quem terminar por   │   │ [Mostrar meu resultado]      │
│ último, ou envie o código.   │   │ [Voltar ao início]           │
│ [Enviar]  [Ler código]       │   └──────────────────────────────┘
└──────────────────────────────┘
```

A tela é a mesma nos dois celulares. "Ler código" aceita convite, resultado e revanche, e o app reconhece o tipo.

## 5. Decisões técnicas

### 5.1 Como guardar as três partidas

| Opção | A favor | Contra |
|---|---|---|
| **A. Um arquivo por partida, escopo próprio** | Formato intacto; uma partida não alcança a outra; telas quase iguais | Exige extrair a gravação de `FileGameRepository` |
| B. Um arquivo com todas as partidas | Um lugar só | Muda o formato, e um erro perde tudo |
| C. SQLite | Consultas fáceis | Dependência e migração para poucos dados |

**Recomendo A.** **[T]** Numa cópia do projeto, o `GameController` rodou dentro de um `ProviderScope` com outro repositório: a jogada foi para o segundo, e o normal teve zero gravações. Os 114 testes de apresentação e de montagem continuaram passando.

O teste mostrou um cuidado: sair da rota descarta o controlador e a gravação pendente de 400 ms. O diário e o duelo precisam gravar ao sair, como `GameScreen.leave` já faz.

### 5.2 Como garantir o mesmo tabuleiro diário

**`Random` com semente não basta entre versões.** A documentação do SDK diz que a sequência "can change between releases of the library" **[C]**. Na mesma versão do app ela é igual, porque o Dart vai compilado junto.

| Opção | A favor | Contra |
|---|---|---|
| A. `Random(semente)` | Nada a escrever | Pode mudar ao atualizar o Flutter, sem conserto simples |
| **B. Sorteio próprio e tabuleiros de referência** | Estável; cerca de 40 linhas; sem arquivos | Uma mudança no gerador ainda muda os tabuleiros |
| C. Tabuleiros prontos no app | Independe do motor | Lista que acaba, ocupa espaço e mostra os próximos dias |

**Recomendo B.** A semente sai de data × 4 + nível. Um teste compara tabuleiros fixos: se o motor mudar, ele falha, e a mudança vira escolha consciente. Isso atende à sua regra, que fala da mesma versão. O diário já aberto não muda, porque o tabuleiro está salvo.

**Nenhum sorteio do diário usa o `Random` do Dart.** Hoje `EnginePuzzleGenerator.drawProfile` sorteia se o Difícil terá teto de 3,8 **[C]**. No diário, esse sorteio e qualquer outro saem do mesmo gerador estável, a partir da mesma semente. Os tabuleiros de referência incluem datas de Difícil com e sem teto.

**[T]** Em 1.000 sementes seguidas por nível, todos os tabuleiros saíram diferentes e nenhuma geração falhou. O pior precisou de 134 tentativas.

O diário limita por tentativas, nunca por tempo. O limite de 10 s de hoje (`generateWithin`) daria erro só nos celulares lentos. Como uma data ruim falharia sempre, a etapa 5 gera todas as datas até 2035.

### 5.3 Meia-noite, data e fuso

- O tabuleiro pertence à data em que foi aberto. Se passar da meia-noite, a conclusão marca essa data.
- Vale a data do calendário do celular. Pessoas em fusos diferentes recebem o mesmo tabuleiro no mesmo dia do calendário.
- A tela confere a data ao abrir e quando o app volta.
- Mudar a data só dá acesso a outro dia. Nada é apagado, e um dia concluído continua concluído.
- Cada dia e nível tem seu arquivo, então o diário de hoje não apaga o de ontem.
- Dias passados podem ser jogados, a partir do mês do lançamento.
- As contas do calendário usam datas UTC, para o horário de verão não pular nem repetir um dia.

### 5.4 Tempo do duelo

| Opção | App morto | Hora alterada | Reinício |
|---|---|---|---|
| A. `Stopwatch`, como hoje | perde | ok | perde |
| B. Hora do celular | ok | erra | ok |
| **C. Relógio desde a inicialização; hora só após reinício** | ok | ok | aproximado |

**Recomendo C**, com `SystemClock.elapsedRealtime()`, que conta o sono profundo, e `Settings.Global.BOOT_COUNT`, que existe desde a API 24. Nosso mínimo é 26 **[C]**.

1. Ao tocar em "Pronto", o app grava os dois relógios, o número de inicializações e o início (agora + 3 s). Só depois mostra a contagem. Se a gravação falhar, o duelo não começa.
2. Tempo = relógio atual − início, enquanto o número de inicializações for o mesmo.
3. A cada gravação da partida, o app guarda o último tempo conhecido.
4. Se o aparelho reiniciou, o tempo é o último conhecido mais a diferença da hora do celular, nunca negativa. O resultado leva a marca "tempo aproximado".

**Limite de 24 horas.** Quando o tempo do duelo chega a 24 horas, ele encerra como desistência. A conta usa o mesmo relógio, então vale com o app fechado: a mudança aparece na próxima abertura, e a derrota é registrada uma vez só. O convite avisa.

Hora alterada **e** reinício no mesmo duelo podem dar um tempo errado. Aceito, porque trapaça está fora do escopo.

### 5.5 Resultado com o menor número de leituras

Um QR passa dados num sentido só. Para os **dois celulares** saberem o resultado, o mínimo é duas leituras. Para as **duas pessoas** saberem, basta uma.

| Opção | Leituras | Problema |
|---|---|---|
| A. Cada um lê o do outro | 2, e mais 1 da revanche | Repetitivo |
| **B. Quem termina por último lê; a revanche leva o resultado de volta** | 1, e mais 1 se houver revanche | Sem revanche nem segunda leitura, um celular não registra |
| C. Perguntar "Quem venceu?" | 0 | Registro manual, sujeito a engano |

**Recomendo B.** Numa série, cada rodada custa duas leituras no total, com o convite seguinte incluído.

### 5.6 Revanche a distância

1. Ana envia o convite. Bruno joga e envia o resultado.
2. Ana cola o resultado e vê a comparação. Se quiser revanche, o app cria um tabuleiro e envia um código só, com o convite novo e o resultado dela.
3. Bruno cola, vê quem venceu e o placar, e joga quando quiser.

São duas mensagens por rodada. Sem revanche, Ana envia só o resultado dela. Cada celular calcula o placar a partir do duelo anterior, então o placar não viaja. Se os dois criarem revanche ao mesmo tempo, quem ler a do outro troca a sua, desde que não tenha começado. Se já começou, o app avisa e mantém a que está em jogo.

### 5.7 Casos especiais do duelo

| Caso | O que acontece |
|---|---|
| Mesmo tempo em segundos | "Empate". Não conta vitória nem derrota |
| Duelo abandonado | Encerra como desistência 24 horas depois do início, mesmo com o app fechado |
| Os dois desistem | "Ninguém terminou". Cada um registra a própria derrota |
| Convite repetido, não jogado | Abre a tela "Pronto" |
| Convite repetido, em andamento | Volta ao duelo, com o tempo correndo |
| Convite repetido, já jogado | Mostra o resultado. Não há segunda tentativa |
| A pessoa lê o próprio código | "Este código é seu" |
| Resultado de duelo desconhecido | "Este resultado é de um duelo que não está neste aparelho" |
| Mesmo convite para várias pessoas | Vale o primeiro resultado recebido |
| Resultado que nunca volta | Fica em "Aguardando resultado", sem cobrança, e pode ser removido. Não conta vitória |
| Outro duelo com um em andamento | É preciso terminar ou desistir antes |
| `duel_game.json` ilegível | O tabuleiro recomeça vazio, com o tempo correndo |
| `duels.json` ilegível | Guarda uma cópia e recomeça. Convites antigos poderiam ser jogados de novo |

### 5.8 Estatísticas: totais ou lista de partidas

| Opção | A favor | Contra |
|---|---|---|
| **A. Só totais** | Pequeno; guarda o mínimo; responde ao que foi pedido | Não dá para recalcular depois |
| B. Lista de todas as partidas | Permite gráficos no futuro | Vira histórico e guarda mais do que o necessário |

**Recomendo A.** Partidas terminadas antes da v1.2.0 não aparecem, porque nada ficou registrado.

Se o arquivo estiver ilegível, ele é renomeado para `stats.unreadable.json`. A contagem recomeça, e a tela avisa uma vez. Diário, duelo e partida normal continuam, porque são arquivos separados.

### 5.9 Leitura de QR

| Opção | Tamanho publicado | Avaliação |
|---|---|---|
| `mobile_scanner` 7.5.1 | ML Kit: 9,9 MB | **Reprovada.** O ML Kit envia métricas de uso ao Google, e a documentação não mostra como desligar |
| `camera` + decodificador em Dart | CameraX: cerca de 2 MB | Declara microfone e armazenamento, que teríamos de remover |
| `flutter_zxing` 4.2.0 | não medido | Traz `camera`, `image_picker` e código C++ |
| **`zxing-android-embedded` 4.3.0 + ZXing `core`** | 152 KB + 608 KB | Só `CAMERA`, com a câmera já opcional. Sem versão nova desde outubro de 2021 |
| CameraX + ZXing `core`, código nosso | cerca de 2,5 MB | Mantido pelo Google, mas exige mais Kotlin |

**Recomendo `zxing-android-embedded`**, atrás da interface `QrScanner`. O risco é a idade dela. Por isso o duelo começa por um teste curto no A34, inclusive com o layout de tela cheia (*edge-to-edge*) do Android atual. Se ela falhar ou exigir remendos, troco por CameraX + ZXing sem insistir, e o resto do duelo não muda. O código de texto funciona sem câmera em qualquer caso.

As imagens da câmera nunca são salvas nem saem do aparelho: cada quadro é lido na memória e descartado.

### 5.10 Relógio, envio de texto e abertura do app

Um canal pequeno em `MainActivity.kt` faz as duas coisas. A alternativa para enviar, `share_plus`, traria várias dependências para abrir uma tela que o Android já tem. Copiar e colar usam `Clipboard`, do próprio Flutter.

Diário e duelo em andamento não podem atrasar a abertura. A tela inicial aparece primeiro, e o cartão do duelo é lido depois do primeiro quadro. As estatísticas só são lidas quando a tela delas abre. O tempo de abertura no A34 é medido antes da etapa 4 e depois das etapas 6 e 12 (`adb shell am start -W`, 20 aberturas a frio, mediana).

### 5.11 Regras que mereceram atenção

1. **Chutar compensa no duelo.** O aviso de erro está sempre ligado e errar não custa tempo. Testar números até acertar pode vencer quem raciocina. Decidido: errar não soma tempo, e os erros aparecem ao lado do resultado.
2. **Um "melhor tempo" único nos duelos mistura níveis.** O Fácil sempre ganharia. Decidido: um por nível, só dos níveis já jogados.
3. **Vitórias e derrotas dependem da troca dos dois resultados.** Com uma leitura só, um dos celulares não registra. Não há como evitar sem rede.
4. **Dicas ilimitadas distorcem os tempos.** Uma partida resolvida só com dicas bateria o recorde. Decidido: ela conta como concluída, mas fica fora do melhor tempo e da média.

Nenhuma regra conflita com os princípios.

## 6. Riscos e testes

| Risco | Como será testado |
|---|---|
| A extração da gravação estraga a partida salva | Os testes de `file_game_repository_test` passam sem edição; atualização da v1.0.1 e da v1.1.0 no emulador, casa por casa |
| Uma partida apaga outra | Teste com as três em andamento: terminar, desistir e recomeçar cada uma e comparar os outros arquivos byte a byte |
| Partida contada duas vezes | Repositório falso que morre entre registrar e apagar; repetir a conclusão |
| Diário muda sem querer | Tabuleiros de referência no motor, rodados também na atualização do Flutter |
| Diário falha numa data | Geração de todas as datas até 2035 |
| Virada do dia | `Today` falso: meia-noite, troca de fuso, data para trás, horário de verão, 29 de fevereiro |
| Tempo do duelo errado | `BootClock` falso para cada caso; no emulador, matar o app, mudar a hora e reiniciar |
| Código malformado trava o app | Milhares de códigos aleatórios, cortados e alterados; os tabuleiros difíceis do protótipo com limite de 1 s no A34 |
| Leitor antigo falha no Android novo | Teste curto no A34, com tela cheia, antes do resto do duelo |
| Abertura mais lenta | Medição no A34 antes e depois do diário e do duelo |
| Texto colado enorme | Texto de 10 MB recusado pelo tamanho, sem travar |
| QR ruim de ler | A34 com outro celular: brilho baixo e tema escuro |
| Permissão a mais | Lista fechada em `check_official.py`, com um teste que reprova um pacote alterado |
| Aparelho sem câmera | `aapt` confere a câmera opcional; emulador sem câmera mostra só "Colar código" |
| Fonte 2x, temas e idiomas | Telas novas em `large_text_test`, no teste de contraste e nas capturas |
| Leitor de tela | Testes de rótulos e roteiro com TalkBack no A34 |

## 7. Etapas

Cada etapa é um ou mais commits locais, com todos os testes passando. Paro no fim de cada bloco para sua revisão.

### Preparação

**0. Escopo nos documentos.** PRD, DECISOES e CONTRIBUTING.
- [x] O PRD descreve as três novidades e mantém rede, contas, ranking e sequência de dias de fora.

**1. Gravação reutilizável.** `JsonFileStore` extraído de `FileGameRepository`.
- [x] `file_game_repository_test` passa sem nenhuma edição.
- [x] O arquivo gravado é idêntico, byte a byte, ao da v1.1.0.

### Bloco A: estatísticas

**2. Registro.** Entidade, arquivo e registro em `CompleteGame`.
- [x] Concluir soma 1 no nível certo; desistir ou descartar não soma.
- [x] Repetir a conclusão da mesma partida não soma de novo.
- [x] Arquivo ilegível vira cópia, e a partida termina normalmente.

**3. Tela.**
- [x] Abre pelo ícone do início; com zero partidas, mostra "Nenhuma partida ainda".
- [x] Sem estouro em 360×720 com fonte 2x, em português e inglês, nos dois temas.

### Bloco B: desafio diário

**4. Partidas isoladas.** Escopo próprio, arquivo próprio e gravação ao sair. As regras da partida (`GameRules`) ficam para a etapa 10, a primeira que precisa delas.
- [x] Jogar e concluir no escopo novo não muda `saved_game.json`.
- [x] Uma jogada feita menos de 400 ms antes de sair está no arquivo.

**5. Tabuleiro por data.** Sorteio próprio, referências e geração até 2035.
- [ ] Os tabuleiros de referência batem no PC (feito), no arm64 e no arm de 32 bits (faltam).
- [ ] Nenhuma data até 2035 falha (feito); p95 abaixo de 0,5 s no A34 (falta medir).

**6. Tela, calendário e conclusão.**
- [x] Quatro níveis por dia; partidas do diário e normal continuam depois de fechar o app.
- [x] Atravessar a meia-noite marca o dia em que a partida foi aberta.
- [x] Nenhum texto fala de dias perdidos ou seguidos.

### Bloco C: duelo

Numeração: no pedido original, os códigos eram a etapa 7 e a câmera, a 8. Aqui
elas são a 8 e a 13. As etapas 8 a 12 foram feitas em 2026-12-27, só com código
de texto e sem envio ao GitHub: o Kotlin do canal ainda não foi compilado.

A ordem deixa a câmera por último: primeiro o teste da biblioteca, depois o duelo inteiro com código de texto, **parada para revisão** e só então o QR no app.

**7. Teste curto da biblioteca de QR.** Um app descartável, com ID próprio, no A34.
- [ ] Lê um convite e uma revanche da tela de outro celular, em modo avião.
- [ ] A tela da câmera fica certa com o layout de tela cheia do Android atual.
- [ ] Se falhar ou exigir remendos, a escolha passa a ser CameraX + ZXing.

Fica no Sudoku Teste, em "Teste no celular"; o roteiro está em `docs/teste-a34`.

**[T]** Cerca de 1 em 50 códigos sai num desenho que o ZXing não acha numa imagem perfeita e perde em parte dos quadros da câmera. O QR tem oito máscaras, que mudam o desenho sem mudar o conteúdo; com outra máscara, o mesmo código foi lido sempre. Na etapa 13, o app deve evitar as máscaras ruins.

**8. Códigos e validação.** Codec e limite no resolvedor.
- [x] Ida e volta de 1.000 tabuleiros por nível.
- [x] Um texto acima do limite é recusado antes de ser processado.
- [x] Nenhum código malformado lança exceção.
- [ ] Nenhum passa de 1 s no A34.
- [x] Um código de versão mais nova mostra a mensagem própria.

**9. Relógio do duelo.** Conferido com relógios simulados e arquivos de verdade; falta no Android.
- [x] App morto por 1 minuto: diferença de até 1 s.
- [x] Hora alterada em 1 hora: o tempo não muda.
- [x] Reinício: tempo coerente e marcado como aproximado.
- [x] 24 horas depois do início, com o app fechado, o duelo abre encerrado como desistência, contada uma vez.

**10. Convite, contagem e partida.**
- [x] Sem pausa e sem dica; o aviso de erro fica ligado e a configuração pessoal não muda.
- [x] O convite avisa do limite de 24 horas.
- [x] Fechar o app na contagem consome a tentativa; repetir o convite não abre outra.
- [x] As partidas normal e diária ficam idênticas depois de um duelo.

**11. Resultado e estatísticas de duelos.**
- [x] Vitória, derrota, empate e desistência com o texto certo nos dois celulares.
- [x] Ler o mesmo resultado duas vezes conta uma vez.

**12. Revanche e placar.**
- [x] Três rodadas a distância, com duas mensagens por rodada depois do primeiro convite.
- [ ] A abertura do app não ficou mais lenta que na medida anterior ao diário.

**Parada para revisão do Rafael.**

**13. QR e câmera no app.**
- [ ] O A34 lê o convite e a revanche na tela de outro celular, em modo avião.
- [ ] Três rodadas no mesmo lugar, com duas leituras por rodada depois do primeiro convite.
- [ ] A permissão só aparece ao tocar em "Escanear"; negar leva ao código de texto.
- [ ] O pacote tem só as permissões previstas. O aumento do APK é medido e informado.
- [ ] A política de privacidade diz, em português e inglês: "A câmera só é usada para ler o QR code do duelo, quando você toca em Escanear. As imagens nunca são salvas nem saem do aparelho."

**14. Fechamento.** Privacidade, textos da loja, capturas, atualização e roteiro no A34.
- [ ] Atualizar da v1.1.0 mantém a partida e as configurações.
- [ ] A política de privacidade explica a câmera, as estatísticas e os códigos.
- [ ] Você aprova o teste no A34. Tag e push só quando você pedir.

## 8. Bibliotecas novas

| Biblioteca | Uso | Licença | Tamanho | Permissões |
|---|---|---|---|---|
| `qr` 4.0.1 (Dart) | Montar o QR; o desenho é nosso | BSD-3-Clause | pequeno, não medido **[S]** | nenhuma, é Dart puro |
| `zxing-android-embedded` 4.3.0 | Tela da câmera | Apache-2.0 | 152 KB | `CAMERA` |
| ZXing `core` (3.5.3 medida; a versão final sai da etapa 7) | Ler o QR | Apache-2.0 | 608 KB | nenhuma **[S]**, é um `.jar` sem manifesto |

São tamanhos dos arquivos publicados. O aumento real do APK deve ficar abaixo de 1 MB **[S]** e será medido na etapa 13. As dependências da `qr` já estão no app (`meta`). As duas bibliotecas de Android precisam ser incluídas à mão na tela de licenças, porque o Flutter só lista pacotes Dart **[S]**.

A `INTERNET` continua removida no manifesto principal **[C]**. O `required="false"` foi lido no manifesto da biblioteca, no ramo principal dela; a etapa 13 confere no APK pronto.

Fontes: [ML Kit, dados coletados](https://developers.google.com/ml-kit/android-data-disclosure) · [ML Kit, termos](https://developers.google.com/ml-kit/terms) · [SystemClock](https://developer.android.com/reference/android/os/SystemClock) · [BOOT_COUNT](https://developer.android.com/reference/android/provider/Settings.Global) · [câmera opcional](https://developer.android.com/guide/topics/manifest/uses-feature-element) · [zxing-android-embedded](https://github.com/journeyapps/zxing-android-embedded) · [qr](https://pub.dev/packages/qr) · [mobile_scanner](https://pub.dev/packages/mobile_scanner)

## 9. Decisões do Rafael (2026-12-26)

1. Partida com dica conta como concluída, mas fica fora do melhor tempo e da média.
2. O desafio diário soma nas estatísticas do nível.
3. Dias passados podem ser jogados, a partir do mês do lançamento.
4. Melhor tempo de duelo por nível, só dos níveis já jogados.
5. Erro no duelo não soma tempo. Aparece ao lado do resultado.
6. Início com dois botões e um ícone. Os quatro níveis continuam a um toque.
