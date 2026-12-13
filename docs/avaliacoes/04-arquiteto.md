# Avaliação: arquiteto de software

O projeto tem uma arquitetura limpa e proporcional ao tamanho do app: o domínio é Dart puro e imutável, as interfaces são pequenas, o motor fica isolado num pacote e a geração roda em `Isolate.run`. O CI é sério, com lint estrito, `--fatal-infos`, cobertura mínima e uma checagem de `INTERNET` no APK. `flutter analyze` não acusa nada e os 115 testes passam. O ponto fraco está na **persistência sob concorrência**. As gravações não são serializadas e todas usam o mesmo arquivo `.tmp`. Isso produz, comprovadamente, salvamentos perdidos, arquivo corrompido (que o app depois apaga, levando a partida junto) e uma partida concluída que volta como "Continuar". Os testes não pegam nada disso porque o repositório falso nunca intercala operações.
**Nota geral: 7/10.** Com a fila de gravação (AR-01/AR-02) e o tratamento de falha de leitura (AR-03), subiria para 8,5.

## O que funciona bem

- **Direção das dependências no domínio.** `lib/domain` importa só `package:meta` e o próprio domínio. `data` depende do domínio. O motor não conhece o app, e `EnginePuzzleGenerator` é o único adaptador entre os dois, com um mapeamento explícito de `Difficulty` para `GenerationProfile`.
- **Entidades imutáveis.** Usam `List.unmodifiable`, `==`/`hashCode` corretos e checagem de tamanho no construtor. As regras ficam nos casos de uso: pausado ou concluído não muda nada, e erros não voltam com o desfazer. Os casos de uso são funções puras e fáceis de testar.
- **Codec compacto e defensivo.** Tem `schemaVersion`, um ponto único de migração (`_migrate`) e validação explícita que não depende dos `assert` (que não rodam no release).
- **Cronômetro.** Soma o tempo acumulado com um `Stopwatch` e não acumula tick a tick. `ElapsedText` só redesenha, sem somar nada.
- **Injeção de dependências.** Usa `overrideWithValue` e os valores iniciais (`initialGameProvider`, `initialSettingsProvider`) são carregados antes do primeiro quadro. Os testes de widget trocam todas as dependências com facilidade.
- **CI/CD.** A chave de assinatura nunca entra no repositório e é apagada do runner com `if: always()`. O release confere que o APK não saiu com a chave de debug. A versão vem da tag.

## Problemas

### AR-01: gravações concorrentes usam o mesmo `.tmp`: salvamento perdido ou arquivo corrompido (e depois apagado)
- **Severidade:** Alta.
- **Tipo:** comprovado no repositório. O gatilho no app é provável.
- **Onde:** `lib/data/repositories/file_game_repository.dart:24,47-58` (todo `save` grava em `saved_game.json.tmp`, sem exclusão mútua) e `lib/presentation/controllers/game_controller.dart:141,254,258-268`. `_saveNow` cancela o timer pendente, mas não espera uma gravação que já está em andamento.
- **Cenário:** o jogador faz uma jogada. 400 ms depois o timer dispara `_saveNow`, que começa a gravar. Durante essa gravação, ele aperta Home (`onHide` → `pause()` → `_saveNow`) ou o botão de pausa/voltar. Agora há duas gravações abertas no mesmo `.tmp`. Também pode acontecer com o `pause()` de `leave()` seguido logo de `StartNewGame` → `save`.
- **Prova:** um teste temporário com `FileGameRepository` real, usando as duas fotos reais (a do timer, com `isPaused:false`, e a da pausa, com `isPaused:true`, 1 byte menor):
  - Com as duas gravações iniciadas juntas, em **30 de 30** rodadas uma delas devolveu `Err` e o arquivo final ficou **corrompido** (`FormatException`; sobra um `}` do conteúdo mais longo).
  - Com a segunda gravação iniciada 0,2 a 6 ms depois, não houve corrupção, mas 18 de 30 rodadas devolveram `Err`. Ou seja, a foto mais nova (pausada, com o tempo certo) foi descartada.
  - Com um histórico grande (1,5 MB) e um atraso de 13 ms, o arquivo saiu corrompido de novo.
  - Na próxima abertura, `load()` não consegue decodificar e **apaga** o arquivo (`file_game_repository.dart:38-42`). **A partida inteira se perde, sem aviso.**
  - No celular, a janela de risco é o tempo de escrita mais o `flush` (fsync), que cresce com o histórico (ver AR-05).
- **Correção:** serializar todas as operações do repositório numa fila (`_tail = _tail.then((_) => _write(s))`), onde `clear` também entra. De preferência com "último vence": se houver uma gravação em andamento, guardar só a foto mais recente para gravar em seguida. Usar um `.tmp` com nome único por gravação. No controlador, `_saveNow` pode devolver a mesma `Future` em andamento. Incluir um teste com um repositório falso que segura cada gravação num `Completer`.

### AR-02: concluir a partida com uma gravação em andamento faz "Continuar" voltar
- **Severidade:** Média.
- **Tipo:** comprovado.
- **Onde:** `game_controller.dart:221-235`. `_complete` cancela só o timer e dispara `CompleteGame` → `clear()` com `unawaited`. O resultado da remoção é ignorado.
- **Cenário:** uma jogada errada na última célula vazia. O timer de 400 ms dispara e a gravação começa. Logo em seguida, o jogador coloca o número certo e a partida termina. `clear()` roda antes do `rename` da gravação em andamento, e o arquivo reaparece com a penúltima versão do tabuleiro.
  - Comprovei com `FileGameRepository` real (timers reais): **9 de 10** rodadas deixaram partida salva depois da conclusão. Também comprovei com um repositório falso que segura a gravação.
  - Na próxima abertura, a tela inicial oferece "Continuar" numa partida que o jogador já concluiu, com a última célula errada.
  - O mesmo acontece se `clear()` falhar (o `Err` é descartado).
- **Correção:** é a mesma fila de AR-01 (o `clear` entra depois da gravação pendente). Além disso, registrar o resultado de `CompleteGame` e tentar de novo. Uma alternativa mais robusta é gravar um marcador `completed` em vez de apagar o arquivo.

### AR-03: falha de leitura vira "sem partida" e a próxima partida nova sobrescreve o salvamento
- **Severidade:** Média.
- **Tipo:** provável.
- **Onde:** `lib/domain/usecases/resume_saved_game.dart:13-17` (`Err` → `null`), `file_game_repository.dart:31-34,36-43` e `game_session_codec.dart:126-132`.
- **Cenário 1:** um erro transitório de I/O ao abrir o app (armazenamento cheio, arquivo bloqueado) devolve `Err`. A tela inicial não mostra "Continuar" e não pede confirmação de descarte (`hasActiveGame` é falso). O jogador toca num nível e `StartNewGame` sobrescreve a partida que ainda estava intacta no disco.
- **Cenário 2:** um APK mais antigo instalado por cima de um mais novo (a distribuição é por APK no GitHub) encontra um `schemaVersion` maior. O D38 manda **apagar**, então a partida feita na versão nova some.
- **Correção:**
  - `ResumeSavedGame` deve distinguir "não há partida" de "não consegui ler" e, no segundo caso, bloquear a sobrescrita (ou avisar).
  - Arquivo corrompido deve ser renomeado para `saved_game.corrupt.json` em vez de apagado.
  - Versão futura: deixar o arquivo no disco e apenas não carregá-lo.

### AR-04: o codec não valida as invariantes entre tabuleiro e solução (o D39 promete mais do que entrega)
- **Severidade:** Média.
- **Tipo:** comprovado.
- **Onde:** `lib/data/codecs/game_session_codec.dart:52-82,97-122` e `lib/domain/entities/game_session.dart:12-27`.
- **Cenário:** em um JSON com uma pista (`g=1`) diferente de `solution` no mesmo índice, `decode` aceitou o arquivo. No teste, a célula 0 ficou com pista 5 e solução 6, e `isMistakeAt(0)` deu verdadeiro. Como pistas não se apagam, **a partida nunca pode ser concluída**.
- O codec também aceita:
  - uma célula preenchida com rascunho (`Cell.withValue` nunca produz isso);
  - boards de `undo`/`redo` com pistas diferentes do tabuleiro atual;
  - uma `solution` que não é uma grade válida.
- O construtor de `GameSession` só confere o tamanho. As invariantes de verdade ("pistas ⊂ solução", "solução válida") não estão em lugar nenhum.
- **Correção:**
  - Mover as invariantes para o domínio. Um `GameSession.validate()` ou o próprio construtor checa pistas iguais à solução, máscara de pistas igual em todos os snapshots, `value != 0 ⇒ notes == 0` e solução válida (o motor já tem `Validator`, mas o domínio não pode depender dele, então a regra precisa ser simples e própria).
  - O codec chama essa validação e converte a falha em `SaveFormatException`.

### AR-05: histórico sem limite com custo O(n²), gravado inteiro na thread de interface
- **Severidade:** Média.
- **Tipo:** comprovado (medido).
- **Onde:** `game_session.dart:89-94` (`[...undoStack, board]` copia a lista toda a cada jogada), `game_session_codec.dart:47-48` e `file_game_repository.dart:50` (`jsonEncode` no isolate principal), além de `main.dart:21-24` (decodifica antes do `runApp`).
- **Medição** (JIT, PC), com sessões de rascunho:

  | Jogadas | Tamanho do JSON | Codificar | Decodificar |
  |---|---|---|---|
  | 100 | 48 KB | 1,3 ms | 0,7 ms |
  | 500 | 267 KB | 4,4 ms | 6,2 ms |
  | 1000 | 521 KB | 8,5 ms | 15 ms |

  - Uma partida de Especialista com muito lápis chega a centenas de jogadas, porque cada candidato marcado conta como uma.
  - Cada gravação, a cada 400 ms de pausa entre toques, recodifica tudo, faz fsync e alarga a janela de AR-01.
- **Custo de mudar depois:** o formato v1 congela "lista de tabuleiros completos". Trocar para diferenças vai exigir migração.
- **Correção:**
  - Agora: limitar o histórico **persistido** (por exemplo, às últimas 200 jogadas, mantendo o desfazer ilimitado em memória) ou fazer o `jsonEncode` em `Isolate.run` quando o arquivo passar de um limite.
  - Na v2 do formato: gravar as jogadas como diferenças (`índice, célula antes, célula depois`).

### AR-06: ciclo entre `app` e `presentation`; `main` monta as dependências à mão
- **Severidade:** Média.
- **Tipo:** estilo/arquitetura.
- **Onde:**
  - `lib/presentation/controllers/game_controller.dart:6` e `settings_controller.dart:2` importam `app/providers.dart`.
  - `app/providers.dart:13` importa `presentation/feedback_service.dart`, e `app/providers.dart:5-7` importa as implementações de `data`. Assim, a apresentação depende transitivamente de `dart:io` e de `FileGameRepository`, o que contraria a tabela de camadas da PRD.
  - `main.dart:21-24` cria `PrefsSettingsRepository` e `FileGameRepository` diretamente, sem passar por `gameRepositoryProvider`. São duas instâncias e duas fontes de configuração. Trocar a implementação do repositório no provedor não muda a leitura inicial.
- **Correção:**
  - Declarar os provedores das **abstrações** fora de `app` (por exemplo, `lib/presentation/di.dart`, lançando `UnimplementedError`) e deixar só os overrides concretos em `app`/`main`.
  - No `main`, criar um `ProviderContainer` com os overrides de base, ler `ResumeSavedGame`/`LoadSettings` a partir dele e entregá-lo ao `UncontrolledProviderScope`.

### AR-07: regras de partida no controlador e contrato de erro inconsistente
- **Severidade:** Baixa.
- **Tipo:** estilo.
- **Onde:** `game_controller.dart:84` (a regra "partida salva abre pausada" fica no `build`) e `:221-235` (a transição para concluída, que soma o tempo, pausa, limpa a seleção e chama `CompleteGame`).
  - Estatísticas ou histórico de partidas (o próximo passo natural) vão exigir mexer no controlador, não num caso de uso.
  - `SaveGame`, `LoadSettings`, `UpdateSettings` e `ResumeGame` só repassam a chamada e não acrescentam nada.
  - O tratamento de erro não segue um padrão:
    - `SettingsRepository.load` devolve `Settings`, não `Result`;
    - `PuzzleGenerator` lança exceção;
    - `StartNewGame` descarta o `Result` do `save` (`start_new_game.dart:29`);
    - `Err` não tem `==`.
- **Correção:**
  - Um caso de uso `FinishGame(session, running) → GameSession` concentra a transição para concluída.
  - Padronizar: portas de I/O devolvem `Result`, e o gerador também (ou documentar o motivo de lançar exceção).
  - Eliminar as classes que só repassam, ou aceitá-las conscientemente como fachada.

### AR-08: o app vai para segundo plano durante a geração e a partida nova começa correndo
- **Severidade:** Baixa.
- **Tipo:** comprovado.
- **Onde:** `game_controller.dart:105-124`.
- **Cenário:** `startNew` está esperando o `Isolate.run` quando chega `onHide`. Como `state` ainda é a partida antiga (pausada ou nula), `pause()` não faz nada. Quando a geração termina, a partida nova é criada com `isPaused=false` e `_startClock()` dispara **com o app oculto**. O teste deu `isPaused=false, running=true`. Ao voltar, o cronômetro contou o tempo em segundo plano.
- A janela é o tempo de criar o isolate e gerar o puzzle, então o caso é raro.
- Depois do `await`, também falta checar `ref.mounted` (Riverpod 3).
- **Correção:** depois do `await`, se o ciclo de vida atual não for `resumed`, criar a partida já pausada. Checar `if (!ref.mounted) return false;`.

### AR-09: `resume()` não é idempotente e zera o trecho em curso
- **Severidade:** Baixa.
- **Tipo:** comprovado, latente.
- **Onde:** `game_controller.dart:128-133`.
- **Cenário:** se `resume()` for chamado com o jogo já correndo, `ResumeGame` devolve a mesma sessão, mas `_startClock()` faz `reset()`. No teste, o tempo caiu de 0,30 s para 0 s.
- Hoje, todos os caminhos de interface pausam antes de retomar, exceto um toque duplo rápido em "Continuar" (`home_screen.dart:61-63`). Basta um caminho novo para o bug aparecer.
- **Correção:** `if (s == null || !s.isPaused || s.isCompleted) return;`.

### AR-10: segredos de assinatura expostos a todos os passos, com actions não fixadas
- **Severidade:** Média.
- **Tipo:** provável (risco de cadeia de suprimentos).
- **Onde:** `.github/workflows/release.yml:137-141`. Os quatro `KEYSTORE_*` estão no `env` do **job**, então ficam visíveis para `actions/setup-java@v5`, `subosito/flutter-action@v2` e o `flutter pub get` (scripts de build de dependências). As actions estão fixadas por tag, que pode mudar de commit, e não por SHA.
- **Correção:**
  - Passar os segredos só no `env` dos passos "Instalar a chave" e "Conferir segredos".
  - Fixar as actions por SHA e habilitar o Dependabot para `github-actions`.
  - Ao gerar o `key.properties`, escapar `\`, `:` e `=` das senhas: `Properties.load` interpreta esses caracteres (`release.yml:168-173`).

### AR-11: o `versionCode` dos APKs por arquitetura não combina com o do universal
- **Severidade:** Baixa.
- **Tipo:** provável. Conferido no `FlutterPlugin.kt:651-722` do SDK instalado.
- **Onde:** `release.yml:186-194`.
- **Cenário:** com `--split-per-abi`, o `versionCode` vira `ABI*1000 + N` (2000+N para arm64), enquanto o universal fica com `N`.
  - Quem instalou o `arm64-v8a` da v1.0.0 (versionCode 2005) e depois baixa o APK **universal** da v1.1.0 (versionCode 6) recebe a mensagem "app não instalado", porque seria um downgrade.
  - Depois de cerca de 1000 execuções do workflow, a numeração dos dois tipos de APK começa a se cruzar.
- **Correção:** publicar só um tipo de APK (arm64 mais o AAB) ou dar ao universal um deslocamento maior. Documentar que não se deve trocar de tipo de APK.

### AR-12: os testes não exercitam concorrência nem o I/O real do controlador
- **Severidade:** Média.
- **Tipo:** testabilidade.
- **Onde:** `test/support/fakes.dart:70-95`. O `FakeGameRepository.save` termina no mesmo microtask, então duas gravações nunca se intercalam. Por isso AR-01 e AR-02 passam despercebidos.
- **Também falta:**
  - teste do `main`/bootstrap;
  - teste de `CompleteGame` com falha;
  - teste de `onHide` durante a geração.
- O piso de cobertura do CI (`ci.yml:51-70`) mede só o motor e o domínio. Justamente `data` (82% em `file_game_repository.dart`) e o controlador, onde estão os bugs, ficam de fora.
- **Correção:**
  - Um `GatedGameRepository` (gravação segura por `Completer`) nos testes do controlador.
  - Um teste de "N gravações simultâneas" no repositório real.
  - Incluir `lib/data` no piso de cobertura.

### AR-13: falha ao gravar na pausa não tem nova tentativa; rotas sem partida mostram tela vazia
- **Severidade:** Baixa.
- **Tipo:** provável.
- **Onde:** `game_controller.dart:258-268`, `router.dart:16-30`, `game_screen.dart:43-46` e `completion_screen.dart:617-619`.
- **Gravação na pausa:** "falha ao gravar é repetida na próxima ação" (D29) não vale para `onHide`. Depois da pausa não há próxima ação, e se o processo morrer, o progresso desde a última gravação bem-sucedida se perde.
- **Rotas:** `/game` e `/done` com `state == null` mostram um `Scaffold` vazio. Hoje isso é inalcançável, mas deixa de ser se um dia houver restauração de estado ou deep link.
- **Correção:** depois de uma falha, tentar de novo com backoff enquanto o app estiver vivo (ou em `onResume`). Um `redirect` no `GoRouter` manda para `/` quando não há partida.

## Ideias para depois da v1

- **Repositório com fila e "último vence"**, e o histórico em formato de diferenças (`schemaVersion: 2`, com migração 1→2 testada a partir de um arquivo v1 real guardado em `test/fixtures`).
- **Um `Clock` injetável** no lugar do `Stopwatch` direto, para testar tempo sem depender do `FakeAsync`.
- **Estatísticas e histórico** num caso de uso `FinishGame` e num `StatsRepository` próprio, sem passar pelo controlador.
- **`integration_test` num emulador do CI** (o runner Ubuntu tem KVM), cobrindo o ciclo Home → voltar, morte do processo e reabertura.
- **Medir no aparelho:** geração, `jsonEncode` com histórico grande e tempo até o primeiro quadro (RNF05).
- **CI:** Dependabot para pub e actions; um bloco `concurrency` só no `ci.yml` chamado por push; job de release reaproveitando o artefato do CI em vez de compilar três vezes.

## Não pude verificar

- **Build Android, APK/AAB e assinatura:** não há SDK Android na máquina, e o workflow de release nunca rodou (D72).
- **A janela real de AR-01/AR-02 num celular** (tempo do fsync em f2fs/ext4). Os testes rodaram num `/tmp` em tmpfs, que tende a encolher a janela, não a aumentar.
- **A sequência real de `AppLifecycleState` no Android 8–15** (por exemplo, multi-janela e "recentes") e se `onHide` chega antes de o processo ser morto em todos os fabricantes.
- **O algoritmo do motor** (fora do escopo; olhei só a API e a integração).

Os testes de prova ficaram fora do repositório, em `/tmp/claude-1000/s/440537155074/scratchpad/probes/`.
