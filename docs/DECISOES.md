# Decisões de implementação

Registro das decisões tomadas durante a implementação. Cada item diz o que foi
decidido, por quê, e onde mudar se a decisão deixar de fazer sentido. As decisões
fechadas antes do início (nome, idiomas, API 26, retrato, arquitetura etc.)
estão na PRD e não se repetem aqui.

## Etapa 1: projeto

| # | Decisão | Motivo | Para mudar |
|---|---|---|---|
| D01 | applicationId `io.github.virafael.sudoku` | Domínio reverso do GitHub Pages do dono do repositório; não muda depois de publicado | `android/app/build.gradle.kts` (namespace e applicationId) e a pasta do `MainActivity.kt` |
| D02 | Licença MIT | Repositório público sem licença fica com todos os direitos reservados | Trocar `LICENSE` |
| D03 | Flutter 3.50.3 stable (Dart 3.14), a mesma no CI e no ambiente local | Versão estável mais recente; o CI usa a mesma | Mudar a versão no workflow e no README |
| D04 | Lint: `very_good_analysis` + `strict-casts`, `strict-inference`, `strict-raw-types` | Conjunto estrito mantido pela comunidade; só dependência de desenvolvimento | `analysis_options.yaml` |
| D05 | `public_member_api_docs` desligada no app e ligada no motor | O motor é uma biblioteca e documenta a API; no app a regra gera ruído | `analysis_options.yaml` |
| D06 | Sem permissão `INTERNET` no manifesto principal, com `tools:node="remove"` | Garante RNF07 mesmo se uma dependência a declarar. Debug e profile mantêm a permissão para o hot reload | `android/app/src/main/AndroidManifest.xml` |
| D07 | `allowBackup=false`, `fullBackupContent=false` e `data_extraction_rules` excluindo tudo do backup na nuvem **e** da transferência entre aparelhos | Decisão da PRD (backup desativado). Também bloqueei a transferência entre aparelhos, pelo RNF07 | `res/xml/data_extraction_rules.xml` |
| D08 | Retrato travado no manifesto (`screenOrientation`) e em `SystemChrome` | O manifesto vale antes do Flutter subir; o `SystemChrome` documenta no código | — |
| D09 | Assinatura de release lida de `android/key.properties`; sem esse arquivo, usa a chave de debug | O build local e o CI de push funcionam sem segredos; só a tag de versão exige a chave real | `android/app/build.gradle.kts` |
| D10 | Removidos `cupertino_icons` e `flutter_lints` do template | O app não usa ícones iOS; o lint foi trocado (D04). APK menor (RNF06) | — |
| D11 | O template do Flutter 3.50 usa `package:material_ui` (o Material saiu do SDK) | Segue o padrão da versão instalada | — |
| D12 | APK e AAB não foram gerados localmente: a máquina não tem JDK nem Android SDK, e instalar o JDK exige `sudo` | O CI (etapa 6) é quem compila o Android | Instalar `jdk17-openjdk` e o Android SDK para builds locais |

## Etapa 2: motor (`packages/sudoku_engine`)

| # | Decisão | Motivo | Para mudar |
|---|---|---|---|
| D13 | Pub workspace (`workspace:` no `pubspec.yaml` da raiz) em vez de dependência por caminho | Um `pub get` e um lockfile para o app e o motor | `pubspec.yaml` |
| D14 | Tabuleiro como `List<int>` de 81 valores (0 = vazio) na API do motor | Simples de copiar para o Isolate e de serializar | — |
| D15 | Solver com MRV (célula com menos candidatos primeiro) | Mantém o backtracking rápido inclusive em puzzles de 17 pistas | — |
| D16 | Gerador sorteia uma meta dentro da faixa e remove pistas até ela; se o resultado sair da faixa ou não cumprir as técnicas, tenta outra solução (até 100 vezes) e depois lança `GenerationException` | A remoção aleatória para quando nenhuma pista pode sair; repetir é mais simples que remoção guiada | `Generator.generate(maxAttempts:)` |
| D17 | Dificuldade por pistas **e** técnicas: Fácil e Médio se resolvem só com singles; Difícil sem restrição; Especialista exige mais que singles | A PRD pede que a dificuldade venha das pistas e das técnicas. Sem isso, cerca de 60% dos puzzles Especialista se resolviam só com singles | Perfis em `lib/domain` (`Difficulty`) |
| D18 | Faixas da PRD mantidas: 36–40, 32–35, 28–31, 22–27 | Todas alcançadas. Em 100 puzzles Especialista, nenhum saiu com 22 pistas (mínimo 23, a maioria com 24–26): a remoção aleatória raramente chega a 22 | Faixas em `Difficulty` |
| D19 | ~~Tempo de geração medido na JIT do PC: Fácil 0,5 ms, Médio 0,3 ms, Difícil 0,4 ms e Especialista 1 ms em média (máximo de 11 ms)~~ Substituída por D78: a medição antiga incluía puzzles fora da faixa de pistas (MG-07) | Muito abaixo do 1 s do RNF05. No celular deve ficar ordens de grandeza abaixo do limite, mas falta medir em aparelho real | — |
| D20 | Cobertura do motor: 96,8% das linhas (`coverage`) | Meta de 90% da PRD | — |

## Etapa 3: domínio e casos de uso

| # | Decisão | Motivo | Para mudar |
|---|---|---|---|
| D21 | O critério de aceite "um número definitivo não pode ser apagado" foi lido como **pistas iniciais fixas não podem ser apagadas**. Números do jogador sempre podem ser apagados | O RF05 e a regra da borracha mandam apagar qualquer número do jogador; o critério só fecha com eles nessa leitura | `EraseEntry` |
| D22 | O campo "provisório ou definitivo" de `Cell` foi retirado | As regras dizem que não existe número provisório | — |
| D23 | Rascunho só em células vazias: tocar um número no modo lápis numa célula preenchida não faz nada | Evita apagar sem querer um número definitivo | `ToggleNote` |
| D24 | Repetir o mesmo número numa célula não faz nada (não conta erro de novo, não entra no desfazer) | Toque duplo acidental não deve pesar | `PlaceNumber` |
| D25 | Erro = número diferente da solução (a solução é única). Cada número errado conta 1, inclusive trocar um errado por outro errado | RF10 | `PlaceNumber` |
| D26 | Desfazer não devolve erros já contados; dica pode ser desfeita e não conta erro | Regra da borracha ("os erros já contabilizados continuam contando") estendida ao desfazer | `UndoMove`, `RequestHint` |
| D27 | (Ordem revista em D83.) Dica: revela a célula selecionada se ela estiver vazia ou errada. Sem seleção, com pista ou com número correto selecionado, revela a primeira célula vazia ou errada na ordem de leitura e a seleciona | A PRD deixava esse caso em aberto. A ordem de leitura é previsível e testável | `RequestHint` |
| D28 | Falha de geração: `StartNewGame` devolve `Err`; a interface mostra a mensagem e oferece tentar de novo | Caso em aberto na PRD | `StartNewGame` |
| D29 | Falha ao salvar não impede a partida; o app salva de novo na próxima ação | PRD, "Erros e robustez" | — |
| D30 | O tempo de jogo fica em `GameSession.elapsed`; o trecho em curso é medido por um `Stopwatch` na apresentação e somado ao pausar | PRD: cronômetro sem somar tick a tick | `PauseGame` |
| D31 | Concluir a partida apaga o salvamento; uma partida concluída encontrada no disco é ignorada | Evita "Continuar" numa partida terminada | `CompleteGame`, `ResumeSavedGame` |
| D32 | Configurações padrão: idioma do celular, tema claro, destacar erros, cronômetro e ocultar números ligados, vibração ligada, som desligado | Tema claro por padrão no sistema de design; os demais como nas telas de referência | `Settings.defaults` |
| D33 | Entidades com `==` escrito à mão, sem geração de código (freezed) | Poucas classes; menos dependências e nenhum passo de build | — |
| D34 | Cobertura do domínio: 95,5% das linhas | Meta de 90% da PRD | — |

## Etapa 4: dados

| # | Decisão | Motivo | Para mudar |
|---|---|---|---|
| D35 | Partida em `saved_game.json` no diretório de documentos do app, gravada de forma atômica (arquivo `.tmp` + `rename`) | Uma interrupção no meio da gravação não corrompe a partida anterior | `FileGameRepository` |
| D36 | O JSON (`schemaVersion: 1`) guarda o tabuleiro de forma compacta: valores em 81 caracteres, pistas em 81 bits e só as células com rascunho | Mantém pequeno o arquivo com o histórico de desfazer | `GameSessionCodec` |
| D37 | As pilhas de desfazer e refazer **também são salvas** | Desfazer continua funcionando depois de fechar e reabrir o app | Retirar `undo` e `redo` do codec |
| D38 | Arquivo ilegível, JSON inválido ou `schemaVersion` desconhecida (inclusive futura) são descartados: o app abre sem partida salva. Falha de I/O vira `Err` e é registrada com `dart:developer log` | PRD, "Persistência" e "Erros e robustez" | `GameSessionCodec._migrate` (o ponto para migrações futuras) |
| D39 | O codec valida tudo explicitamente, sem depender dos `assert`, que não rodam no release | Um arquivo adulterado não pode criar um estado impossível | — |
| D40 | Configurações em `shared_preferences` (API clássica `SharedPreferences`), uma chave por campo, gravadas como o nome do enum. Valor ausente, desconhecido ou de tipo errado volta ao padrão, campo a campo | Compatível com versões futuras que adicionem ou removam opções | `PrefsSettingsRepository` |
| D41 | `EnginePuzzleGenerator` sorteia uma semente e gera com `Isolate.run`; nos testes de widget pode rodar sem Isolate | RNF05; a semente torna a geração reproduzível quando preciso | — |

## Etapa 5: telas e tabuleiro

Capturas (geradas nos testes, fonte Roboto) em [docs/screenshots](screenshots).

| # | Decisão | Motivo | Para mudar |
|---|---|---|---|
| D42 | Barra de ações com **quatro** botões: Desfazer, Refazer, Lápis e Dica. A borracha fica no teclado, como no design | O design não tinha Refazer, que a PRD exige (RF06) | `GameToolbar` |
| D43 | Título da tela de jogo só com o nível ("Médio"), sem "Clássico ·" | A PRD manda mostrar o modo só quando houver mais de um | `GameScreen` |
| D44 | Pausa: tabuleiro com opacidade de 25%, **sem desfoque**, e "Partida pausada" por cima; o teclado dá lugar a "Retomar" e "Voltar ao início" | A PRD diz "esmaecido, sem ser ocultado"; o desfoque do design escondia os números | `_PausedBoard` |
| D45 | Linhas grossas do tabuleiro em `ink` (tokens), não no cinza `#5c554d` do canvas | Tokens e README do sistema de design definem `ink` | `BoardPainter._drawGrid` |
| D46 | Fundo das telas em `surface-raised` e cards, tabuleiro e teclado em `surface` | É o que as telas de referência fazem (o token descreve o inverso). Segui o visual aprovado | `AppTheme._build` |
| D47 | Cards com raio de 20px (`radius-lg`), não os 16px do canvas | Valor do token | `SudokuTokens.radiusLg` |
| D48 | Texto sobre a célula selecionada é sempre escuro (`#1a1714`), inclusive no tema escuro | `selected-cell` é igual nos dois temas; com o `ink` claro o contraste cairia para ~1,7:1. Um teste confere 4,5:1 | `SudokuTokens.onSelectedCell` |
| D49 | Pistas em peso 600 e números do jogador em 500, na mesma cor (como no design). Erro: cor `error`, peso 700 e sublinhado | O README pede que o erro não dependa só da cor | `BoardPainter._drawNumber` |
| D50 | Destaques: célula selecionada (`selected-cell` + borda de 2px), mesma linha/coluna/bloco (`highlight`) e todas as ocorrências do número selecionado ou da última tecla tocada (`accent-soft`) | RF07 e RF07a | `BoardPainter._backgroundFor` |
| D51 | Tecla sem seleção só destaca o número (RF07a); não insere em lugar nenhum | Evita jogada acidental | `GameController.inputNumber` |
| D52 | Tecla de número completo some, mas o espaço fica vazio para o teclado não se mexer | Estabilidade do toque | `NumberPad` |
| D53 | Cronômetro oculto: o botão de pausa continua na tela | A pausa continua útil sem o tempo à vista | `GameScreen` |
| D54 | Salvamento 400 ms após a última ação (agrupa toques seguidos), e na hora ao pausar, voltar ao início ou o app sair da tela (`AppLifecycleListener.onHide`). Ao salvar com o jogo correndo, o tempo em curso entra no arquivo | PRD, "Estado e fluxo de dados" | `GameController.saveDelay` |
| D55 | Partida salva sempre abre pausada; "Continuar" retoma. Ao voltar de segundo plano, a partida fica pausada até tocar em "Retomar" | Ninguém perde tempo de cronômetro sem estar olhando | `GameController.build` |
| D56 | Abrir as Configurações pelo menu (⋯) durante o jogo pausa o cronômetro e o retoma ao voltar | O tempo não corre fora do tabuleiro | `GameScreen.openSettings` |
| D57 | Vibração: toque leve em cada tecla, forte no erro, média na conclusão. Som: clique do sistema nas teclas e alerta no erro. Sem plugins: `HapticFeedback` e `SystemSound` | Nenhuma permissão nova; APK menor | `FeedbackService` |
| D58 | Idioma: celular em qualquer variante de português abre em pt-BR; qualquer outro idioma abre em inglês. A troca nas configurações vale na hora | RF17 e critério de aceite | `SudokuApp.resolveLocale` |
| D59 | Tema padrão claro, com opção Escuro e Sistema (como no design) | README do sistema de design: "Tema claro por padrão" | `Settings.defaults` |
| D60 | Material vem do pacote `material_ui` (o Flutter 3.50 tirou o Material do SDK), inclusive as traduções `GlobalMaterialLocalizations` | Padrão da versão instalada | — |
| D61 | Textos em ARB (`lib/l10n`), com inglês como modelo; o código gerado não é versionado (`flutter pub get` o gera) | RNF10, nenhum texto fixo no código | `l10n.yaml` |
| D62 | Cada célula do tabuleiro tem rótulo de acessibilidade ("Linha 1, coluna 3: 4") e aceita toque pelo leitor de tela; os testes de widget usam esses rótulos | Acessibilidade básica (RNF08) e testes que não dependem de pixels | `BoardPainter.semanticsBuilder` |
| D63 | Cobertura: domínio 96%, dados 93%, apresentação 97% | Meta de 90% da PRD (motor e domínio) | — |

## Etapa 6: CI

| # | Decisão | Motivo | Para mudar |
|---|---|---|---|
| D64 | CI em todo push de branch e em pull requests: formatação, `analyze --fatal-infos` (avisos `info` também quebram), testes do app e do motor | Lint estrito de fato | `.github/workflows/ci.yml` |
| D65 | O CI falha se a cobertura do motor ou do domínio cair abaixo de 90% | Meta da PRD | Passo "Cobertura" |
| D66 | Todo push também compila o APK de release (com a chave de debug) e confere que ele **não** declara `INTERNET` | É o único lugar onde o build Android roda (não há SDK local, D12); valida o RNF07 a cada mudança | Job `android` |
| D67 | Release só por tag `v*.*.*`: o workflow chama o CI, gera APK e AAB, confere que a assinatura não é a de debug e publica uma release no GitHub com os dois arquivos | Plano da etapa 6 | `.github/workflows/release.yml` |
| D68 | Versão do app = tag sem o `v`; `versionCode` = número da execução do workflow | Sempre crescente, sem editar o `pubspec.yaml` a cada release | Passo "Versão a partir da tag" |
| D69 | Secrets: `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`. **Não criei a chave nem os secrets**: são credenciais suas. O README tem os comandos | Assinatura é identidade do app; precisa de cópia de segurança sob seu controle | README, seção Assinatura |
| D70 | Nenhuma tag foi criada: a primeira release falharia por falta dos secrets | — | `git tag v1.0.0 && git push origin v1.0.0` depois de cadastrar os secrets |
| D71 | APK universal de release: **50 MB** (primeira medida, no CI, com as três arquiteturas). É o tamanho do **arquivo** (as bibliotecas nativas vão sem compressão), não o do download. A release publica também APKs por arquitetura (`-arm64-v8a`, `-armeabi-v7a`, `-x86_64`), que devem ser menores, mas **ainda não foram medidos**; para celulares atuais, use o `arm64-v8a`. A Play Store usa o AAB e entrega só a parte do aparelho | RNF06 ("o mais leve possível"; alvo a definir na PRD) | `release.yml`, passo "APK e AAB" |
| D72 | O workflow de release **nunca rodou** (precisa dos secrets e de uma tag). O CI de push valida o mesmo build Android, só com a chave de debug | — | Primeira tag |

## Etapa final: conferência com a PRD

| # | Decisão | Motivo | Para mudar |
|---|---|---|---|
| D73 | RF10 diz "cor configurável". Implementei como **liga/desliga** do destaque de erros (RF15 lista "destaque de erros" entre as configurações), sem seletor de cor. Com o destaque desligado, o número errado fica com a cor normal, mas o erro continua contado | Seletor de cor não aparece nas telas nem nos tokens | `Settings.highlightErrors` |
| D74 | O critério de aceite diz "um número definitivo não pode ser apagado", e o RF05 diz "apagar qualquer número, definitivo ou de rascunho". Li "definitivo" do critério como **número inicial (pista)**: pistas não se apagam; números do jogador e rascunhos, sim | É a única leitura que não contradiz o RF05 nem a decisão registrada "número errado pode ser apagado" | `EraseEntry` |
| D75 | RNF08: o tabuleiro e o teclado usam tamanhos fixos (como o design); o resto do texto segue a fonte do sistema. Um teste abre todas as telas com fonte 2× num celular de 360×720, em pt e en, sem estouro. A linha do cronômetro limita o aumento a 1,5×, e o card "Continuar" empilha o botão quando a fonte é grande | Acessibilidade básica sem quebrar a grade 9×9 | `large_text_test.dart` |

## Avaliações por persona

Seis avaliações independentes, cada uma com um perfil (usuário novo, jogador experiente, designer, arquiteto, especialista no motor e QA de acessibilidade), deram média 6,6/10. As decisões abaixo aplicam o que não contraria a PRD. Os códigos entre parênteses (AR-01, JE-02…) identificam os achados; os relatórios completos estão no histórico do Git (pasta `docs/avaliacoes`, removida depois da v1.0.0), e o que ficou pendente está no [guia de contribuição](../CONTRIBUTING.md#ideias-e-pend%C3%AAncias).

| # | Decisão | Motivo | Onde |
|---|---|---|---|
| D76 | Gravação da partida numa fila única: cada `save` espera o anterior, gravações seguidas se fundem na mais recente e `clear` entra na mesma fila. O `.tmp` tem nome único por gravação | Duas gravações simultâneas corrompiam o arquivo (AR-01), e concluir com uma gravação em andamento fazia "Continuar" voltar (AR-02). O teste de concorrência falhava antes da correção | `FileGameRepository` |
| D77 | Arquivo ilegível é renomeado para `saved_game.unreadable.json`, não apagado. A decodificação confere invariantes (solução válida, pistas iguais à solução, mesmas pistas em todo o histórico, contadores não negativos) e recusa o que não bate | Uma falha de leitura apagava a partida (AR-03); um arquivo incoerente gerava uma partida impossível (AR-04, QA-09). O arquivo guardado permite recuperar à mão | `FileGameRepository`, `GameSession.invariantViolation` |
| D78 | Motor: o `Rater` resolve como uma pessoa, sempre com a técnica mais simples, e dá a nota da técnica mais difícil usada (16 técnicas, de 1,2 a 7,0; 10 = não resolve). O gerador cava até a faixa de nota do nível e recomeça se passar dela. Níveis: Fácil 36–40 pistas e nota ≤ 1,2; Médio 30–35 e 1,5–2,3; Difícil 26–31 e 2,6–4,1; Especialista 22–27 e 4,2–7,0. Medido na JIT do PC (200 por nível): média de 0,3/0,6/4/9 ms e máximo de 46 ms | 79–85% do Difícil se resolvia só com singles e Médio jogava igual a Fácil (MG-01, JE-02..04). Faixas de nota sem sobreposição tornam cada nível um degrau. O pior caso fica bem abaixo do 1 s do RNF05, mas ainda falta medir no celular | `Rater`, `Generator`, `Difficulty` |
| D79 | Sem simetria nas pistas | A simetria limitava a cavada e não faz parte da PRD (MG-05). Pode voltar como opção | `Generator` |
| D80 | Com "Destacar erros" desligado, o erro não se denuncia: o contador some da tela de jogo (o total aparece na conclusão), a vibração e o som de erro viram os de um toque comum, e a tecla completa some com nove ocorrências, certas ou não | DS-10, JE-08 e NU-11. O RF10 continua valendo com o destaque ligado (padrão). O contador escondido é uma leitura da pendência "contador" da PRD | `GameScreen`, `GameController.inputNumber` |
| D81 | Cores: números do jogador em azul-ardósia (`inkEntry` #2F5D8A; #9CC3E8 no escuro), pistas em `ink`. Números iguais destacados em azul-claro (`sameNumber`), não salmão. Linha, coluna e bloco mais fortes (#E3DACB; #36302A no escuro). Erro na célula selecionada em #8F2200 (4,9:1). No escuro, a página usa o tom mais escuro e cards e tabuleiro ficam um degrau acima | Pista e jogada se confundiam (NU-02, DS-03, JE-09); salmão parecia erro (NU-01); erro selecionado no escuro tinha 1,43:1 (DS-02, QA-03); a elevação do escuro estava invertida (DS-06). Um teste confere o contraste de todos os pares | `SudokuTokens`, `BoardPainter`, `unit_test` |
| D82 | Colocar um número limpa esse candidato dos rascunhos dos 20 vizinhos, no mesmo passo de desfazer. Os rascunhos do número destacado acendem. ~~Tocar numa casa vazia mantém o número destacado~~ (revista na D93); apagar tira o destaque | JE-01, JE-06, JE-05 e QA-14 | `Board.placeAndClearPeerNotes`, `BoardPainter`, `GameController.selectCell` |
| D83 | Dica: célula selecionada (se vazia ou errada) → primeira célula errada → uma célula dedutível por naked ou hidden single → primeira vazia. A partida conta as dicas (dica desfeita continua contando) e a conclusão mostra "Fácil · 0 erros · 2 dicas". Dica, desfazer e refazer selecionam a célula cujo número mudou (não o vizinho que só perdeu um rascunho) e a marcam com um anel por 0,9 s (sem anel com animações desligadas) | JE-10, JE-11, JE-12, NU-12 | `RequestHint`, `GameSession.hintsUsed`, `SudokuBoard` |
| D84 | Retorno: toque ignorado (pista, lápis sobre número) dá um clique leve diferente e uma linha de texto explica. A mesma linha mostra "Toque numa casa e depois num número" até a primeira jogada e "Lápis ligado: os números viram anotações" com o lápis. No lápis, as teclas mostram o número menor com um lápis no canto e se anunciam "Anotar N". A borracha ganhou nome | NU-03, NU-04, NU-05, JE-07, NU-06. Sem tutorial, que a PRD não prevê | `_StatusLine`, `NumberPad` |
| D85 | Leitor de tela: cada jogada, dica, desfazer, pausa e retomada é anunciada; o contador de erros é região viva; o lápis é lido como alternância; o tabuleiro não tem mais um nó sem rótulo por cima das células; títulos de seção são cabeçalhos | QA-01, QA-02, QA-05, QA-06, QA-13. Navegação por linha ou bloco veio depois, com ações do leitor de tela | `_Announcer`, `SudokuBoard`, `GameToolbar` |
| D86 | Release: só APKs `arm64-v8a` e `armeabi-v7a` e o AAB; sem universal e sem `x86_64` | Os versionCodes dos APKs separados (ABI×1000 + N) não combinam com o do universal (N): trocar de tipo falharia como downgrade (AR-11). `x86_64` só serve a emuladores | `release.yml` |
| D87 | CI: actions fixadas por SHA (com a versão em comentário) e Dependabot mensal para elas; segredos só no `env` dos dois passos que os usam; senhas escapadas no `key.properties`; piso de 85% de cobertura em `lib/data` | AR-10 e AR-12 | `ci.yml`, `release.yml`, `dependabot.yml` |
| D88 | Camadas: os provedores das interfaces ficam em `presentation/di.dart` e lançam erro sem override; `app/providers.dart` só liga as implementações. O `main` cria cada repositório uma vez, usa-o na leitura inicial e o entrega ao app por `appOverrides`, num `ProviderScope` só (um contêiner filho faria os controladores lerem os valores padrão). Assim há uma só fila de gravação. `app_overrides_test` monta o app como o `main`. Um teste falha se `presentation` importar `data`, `app` ou `dart:io` | AR-06. Com a fila de D76, dois repositórios no mesmo arquivo seriam duas filas | `di.dart`, `main.dart`, `architecture_test.dart` |
| D89 | Ciclo de vida: partida gerada com o app oculto nasce pausada; `resume` só age numa partida pausada; dois pedidos simultâneos geram uma partida; as configurações abertas pelo jogo só retomam se o app não saiu da tela no meio-tempo; um salvamento que falhou é repetido quando o app volta | AR-08, QA-07, AR-09, QA-10, QA-08, AR-13 | `GameController` |
| D90 | Telas: teclado e ações juntos embaixo, tabuleiro centrado no espaço que sobra; teclas de 56 px; barra e teclado limitam a fonte a 1,3×; na pausa, o rótulo fica numa pílula e a seleção some; engrenagem no lugar do menu ⋯; seta de voltar padrão; seletor de tema com 48 px; nas Configurações, o controle fica na borda direita (largura máxima de 180 px); indicador de carregamento depois de 150 ms; a falha de geração na conclusão oferece "Tentar de novo" por 8 s | DS-01, DS-04, DS-05, DS-07, DS-08, DS-09, DS-13, DS-14 e equivalentes | telas e widgets |
| D91 | Textos: "Descartar e começar", "A partida no nível Médio…", "Vibração e som", "Do sistema" para idioma e tema, "Voltar ao início"/"Back to start", "Não foi possível criar a partida", "anotações" em vez de "rascunho" no leitor de tela | DS-15, DS-16, NU-13, NU-14 | ARB |
| D92 | Adiados: ~~histórico em formato de diferenças e gravação fora da thread de interface (AR-05)~~ (feito depois); ~~regras de conclusão num caso de uso (AR-07)~~ (feito depois); ~~níveis ancorados embaixo na tela inicial (DS-17)~~ (feito na D95); ~~linhas finas com 3:1~~ (feito depois; QA-12: as linhas grossas, que delimitam os blocos, já passam; as finas a 3:1 pesariam demais na grade). Não aplicados por contrariar a PRD: ocultar o tabuleiro na pausa (JE-13), estatísticas e tutorial | Prioridade menor ou fora do escopo da PRD | — |
| D93 | O número destacado é sempre o da célula selecionada; uma célula vazia não destaca nenhum, nem ao anotar nela. A tecla só destaca quando não há célula selecionada | Pedido após o uso: o destaque ficava preso no último número. Revê a parte da D82 que vinha do JE-05 | `GameState.highlightNumber` |
| D94 | Duas opções novas, ligadas por padrão: "Destacar números iguais" (também as anotações) e "Destacar linha, coluna e bloco". A célula selecionada continua sempre marcada | Pedido após o uso: poder jogar sem esses auxílios | `Settings`, `BoardPainter` |
| D95 | Tela inicial: título e "Continuar" no alto, níveis no fundo, a 16 px da borda ou da barra de gestos; rola se não couber. O aviso de falha na geração aparece acima dos níveis | Pedido após o uso; retoma o DS-17, adiado na D92 | `HomeScreen` |
| D96 | Tempo de jogo medido por uma interface `Clock` (só anda para a frente, sem data), fornecida por `clockProvider`; nos testes, um relógio falso anda sob comando | Testes de pausa e tempo previsíveis, sem depender do tempo real; mudar a hora do celular não altera a partida (#16) | `Clock`, `GameController` |
| D97 | O caso de uso `CompleteGame` recebe a sessão e o tempo em curso, soma o tempo, para a partida e apaga o salvamento; o controlador só limpa a seleção e dá o retorno tátil | A regra de conclusão estava no controlador e não tinha teste de unidade (AR-07, #4) | `CompleteGame`, `GameController` |
| D98 | O histórico guarda só as células que cada jogada mudou (`BoardDelta`), não o tabuleiro inteiro. Formato salvo na versão 2; a versão 1 é convertida ao abrir. O JSON é montado num Isolate. A leitura confere se o histórico encaixa no tabuleiro | O arquivo e a gravação cresciam rápido com o número de jogadas (AR-05, #3): agora são menos de 20 bytes por jogada, contra cerca de 200 | `BoardDelta`, `GameSessionCodec`, `FileGameRepository` |
| D99 | Linhas finas do tabuleiro com cor própria (`gridLine`: 3,4:1 no claro, 3,5:1 no escuro) e linhas dos blocos de 2 para 3 px. `lineSoft` continua nos divisores das listas | A 3:1 as linhas finas competiam com as dos blocos; engrossar as dos blocos devolve a hierarquia sem um modo de alto contraste (QA-12, #6). Sobre as células destacadas o contraste cai para cerca de 2,6:1 | `SudokuTokens`, `BoardPainter` |
| D100 | Opção "Destacar números repetidos", desligada por padrão: fundo amarelo e um triângulo no canto de cada número repetido na linha, coluna ou bloco, inclusive as pistas. O leitor de tela diz "repetido" | Com "Destacar erros" desligado, nada apontava um conflito visível. Compara só o tabuleiro, então não revela a solução (#10) | `Board.conflicts`, `BoardPainter`, `describeCell` |
| D101 | Cada tecla mostra no canto quantos daquele número faltam, e o leitor de tela diz "Número 4, faltam 7". Com "Destacar erros" desligado, os errados entram na conta | Contar no tabuleiro era o único jeito de saber (#8); a regra da conta é a da D80, para não denunciar o erro | `GameSession.remaining`, `NumberPad` |
| D102 | "Preencher anotações" aparece na linha de avisos só com o lápis ligado, e a linha passou de 36 para 48 px. Substitui as anotações existentes e se desfaz num passo. O aviso do lápis virou "Lápis ligado" | No Especialista eram cerca de 270 toques (#9). Ali a barra de ações continua com quatro botões, e a altura fixa evita que o tabuleiro mude de tamanho | `FillNotes`, `_StatusLine` |
| D103 | Modo opcional "Escolher o número antes das casas": a tecla prende o número (cores invertidas, lida como alternância), cada toque numa célula vazia o insere ou anota, e uma célula com número só é selecionada, para apagar. O número solta ao tocar de novo na tecla, ao completar os nove ou ao desligar o modo | É o fluxo preferido de quem preenche um número por vez (#13). Uma jogada nunca substitui outra sem querer | `GameState.pinnedNumber`, `GameController`, `NumberPad` |
| D104 | Opção "Dica em dois passos", desligada por padrão: o primeiro toque diz a técnica e contorna a linha, coluna ou bloco; o segundo revela o número a que ela leva. Ignora a célula selecionada, porque explica o próximo passo lógico. Só o segundo passo conta como dica | Quem quer aprender recebe o raciocínio antes da resposta, e o RF08 continua valendo para os demais (#11) | `Rater.nextStep`, `ExplainHint`, `EngineTechniqueFinder` |
| D105 | O número que entra e o quadrado da seleção crescem de 90% a 100% em 120 ms (desaceleração). Sem animação quando o sistema pede menos movimento | O número aparecia de uma vez (#14). Curta o bastante para não atrasar quem joga rápido; um toque novo recomeça a animação | `SudokuBoard`, `BoardPainter` |
| D106 | Cada célula tem ações do leitor de tela para ir ao próximo bloco, bloco anterior, próxima linha e linha anterior, mantendo a posição. As células viraram widgets `Semantics` sobre o desenho | Andar célula a célula custava até 80 gestos (QA-13, #7). A semântica do `CustomPainter` não aceita ações personalizadas. **Falta testar com o TalkBack num aparelho** (#18) | `BoardSemantics` |
| D107 | A conclusão mostra uma miniatura (216 px) do tabuleiro resolvido, sem efeito; o leitor de tela lê só "Tabuleiro resolvido" | Quem joga em revista gosta de olhar o jogo pronto (#12). Informa sem gamificar (RF14) | `CompletionScreen`, `BoardPainter` |
| D108 | Opção "Cores do papel de parede", desligada por padrão e visível só quando o sistema informa a cor (Android 12+). Cada texto e linha é escurecido ou clareado até o contraste mínimo; erro e repetido mantêm os tons próprios. Dependência `dynamic_color`, que não declara permissões. A cor é lida ao abrir o app | Material You sem perder a legibilidade nem confundir pista, jogada e erro (#15). O teste confere 75 cores nos dois temas | `dynamicTokens`, `AppTheme`, `main` |
| D109 | Testes num emulador Android em workflow próprio, só na `main`, nos branches `teste/…` e sob demanda. `integration_test` cobre início, Continuar, reabrir e concluir; a morte do processo fica num script com adb, porque um teste não pode matar o próprio app | Nada cobria o app no Android de verdade (#17). Fora do `ci.yml`, não atrasa os PRs nem o release | `integration_test`, `tool/e2e`, `e2e.yml` |
| D110 | `Rater.explain` devolve os passos até o próximo número com padrão, candidatos usados e eliminados. Os detalhes só são gravados nessa chamada, não na geração. Eliminações que não ajudam a chegar ao número são descartadas, seguindo de trás para a frente os candidatos cuja ausência cada passo exige | Base da dica que ensina: `nextStep` dizia só a técnica e uma unidade. O teste prova cada eliminação por força bruta | `LogicStep`, `Rater.explain` |
| D111 | Técnica W-Wing no `Rater`, nota 4,5 | Tirar a contradição do Especialista deixaria só XY-Wing e XYZ-Wing. O teste prova por força bruta pelo menos 100 usos | `Technique.wWing` |
| D112 | Técnica Unique Rectangle no `Rater`, só o tipo 1, nota 4,6 | É o tipo mais fácil de explicar. Depende de a solução ser única, o que o gerador garante; a explicação ao jogador precisa dizer isso | `Technique.uniqueRectangle` |
| D113 | Técnica XY-Chain no `Rater`, nota 6,0: a cadeia mais curta, de 4 a 8 células | Cadeias longas são difíceis de acompanhar numa dica; três células já é o XY-Wing | `Technique.xyChain` |
| D114 | Faixas de nível: Fácil até 1,5; Médio 2,3–2,8 com pelo menos 2 passos além de achar o único lugar; Difícil 3,0–4,1 com pelo menos 3 eliminações; Especialista 4,2–6,0, sem contradição. A contradição continua no avaliador, para as dicas de partidas já salvas | O Especialista exigia tentativa e erro em 75% dos puzzles, e o Médio quase só pedia o básico. Em 1000 puzzles por nível, nenhuma falha de geração; o Médio e o Difícil ficaram mais lentos de gerar | `Difficulty`, `GenerationProfile.minSteps` |
| D115 | App de medição em `tool/bench`, com ID próprio (`.medicao`) pela propriedade Gradle `medicao`. Usa as mesmas sementes de `measure.dart` | Medir no celular sem instalar por cima do Sudoku nem perder a partida salva, e comparar com o PC | `tool/bench`, `bench.yml` |
| D116 | Se a geração esgotar as 200 tentativas, o app repete em até 10 rodadas ou 10 segundos no total, o que vier primeiro, no mesmo Isolate, antes de mostrar "Não foi possível criar a partida" com "Tentar de novo" | Uma rodada azarada não deve virar erro para o jogador; os limites evitam uma espera longa | `EnginePuzzleGenerator.retry` |
| D117 | Em 30% das partidas, o Difícil tem nota máxima 3,8 em vez de 4,1. O filtro de 3 ou mais eliminações continua valendo | O Skyscraper era a técnica mais difícil em 52% do nível. Com 30%, medido em 3000 puzzles, o par nu fica em 40,5% e o Skyscraper em 33,8%; com 50%, o par nu iria a perto de 46%. No Galaxy A34, a geração com teto tem p95 de 299 ms | `Difficulty.cappedShare`, `EnginePuzzleGenerator.drawProfile` |
| D118 | Não manter um tabuleiro pronto por nível, gerado em segundo plano. No Galaxy A34, em release, 200 tabuleiros por linha e nenhuma falha: Fácil mediana 0,9 ms, p95 2,6, máx. 3,3; Médio 30, 102 e 280; Difícil 25, 120 e 179; Difícil com teto de 3,8 71, 299 e 530; Especialista 36, 152 e 294. A dica mais demorada levou 5,6 ms | O p95 ficou abaixo da meta de 0,5 s nesse aparelho em todos os níveis. Gerar na hora é mais simples e não gasta bateria à toa | `EnginePuzzleGenerator` |
| D119 | Cada célula conta no máximo uma dica por partida. As já contadas vão para o arquivo salvo, num campo opcional (`hinted`); a versão do formato não muda e partidas antigas abrem sem ele. Revê D83, em que pedir de novo a dica desfeita contava outra vez | A dica explicada conta quando a explicação abre, e fechar, reabrir, desfazer ou fechar o app no meio não pode contar a mesma dica de novo | `GameSession.countHint`, `GameSessionCodec` |
| D120 | Dica explicada, ligada por padrão, num painel que cobre as ações e o teclado sem mudar o tabuleiro. Três camadas: onde olhar, por que funciona (um passo por vez) e o número, que pode ser visto desde o início. Conta ao abrir a segunda camada ou ver o número. Explica o próximo passo lógico, não a célula selecionada. Enquanto está aberta, as casas do raciocínio mostram os números possíveis pelas regras, não as anotações do jogador, que voltam ao fechar. Revê D104 | A dica deve ensinar a técnica, não só entregar o número. Região contornada, casas com borda e letra, círculo e risco: nada depende só da cor | `HintPanel`, `HintMarks`, `FindHint`, `hint_text.dart` |
| D121 | Com um número errado no tabuleiro, a dica trata só dele. Se o destaque de erros está desligado, diz apenas que há um erro e pergunta se a pessoa quer ver onde; ver onde conta como dica | Quem desligou o destaque não quer descobrir o erro sem pedir, e nenhuma dedução vale com um número errado | `MistakeHint`, `HintPanel` |
| D122 | A dica direta também pergunta antes de mostrar ou corrigir um número errado quando o destaque de erros está desligado, com qualquer célula selecionada. Com o destaque ligado, corrige na hora, como antes | O erro não pode se denunciar sem a pessoa pedir, em nenhum dos dois modos | `GameController.hint` |
| D123 | App "Sudoku Teste" em `tool/hint_lab`: o app completo mais uma lista com uma partida pronta por técnica. ID `.teste` pela propriedade Gradle `teste`. O oficial parte de `lib/main.dart` e não importa nada de `tool/`; o CI confere que o texto da lista não está no APK oficial | Ver as 19 explicações no celular sem depender da sorte, ao lado do Sudoku e sem tocar na partida salva | `tool/hint_lab`, `teste.yml`, `hint_lab_test` |
| D124 | O build de release falha sem `android/key.properties`. A chave de debug só entra a pedido, por propriedade do Gradle: `chaveDebug` (CI), `medicao` e `teste`. Revê D09 | Antes, faltar a chave gerava em silêncio um APK que não atualiza o app instalado | `android/app/build.gradle.kts`, `ci.yml` |
| D125 | `tool/release/check_official.py` recusa um APK ou AAB com o ID, o nome ou as partidas dos apps de teste, com `INTERNET` ou com biblioteca de 64 bits sem alinhamento de 16 KB. Roda no CI e antes de publicar a release; o workflow do Sudoku Teste confere que ele recusa o APK de teste | Um verificador que nunca reprova nada não prova nada | `tool/release`, `ci.yml`, `release.yml`, `teste.yml` |
| D126 | O AAB leva o mesmo `versionCode` do APK arm64 da release (2000 + número da execução), e o release confere que ele passou de 2003, o da v1.0.1. Revê D68 | Com o número puro (4, 5…), a versão da Play Store seria menor que a do APK do GitHub (2003), e o Android recusaria a atualização | `release.yml` |
| D127 | O workflow "Emulador" atualiza a v1.0.1 (compilada da tag) para a versão atual, com a mesma chave: compara a partida casa por casa e as configurações, e resolve só com dicas uma partida de Especialista criada na versão antiga | Quem já joga não pode perder a partida; no Especialista antigo a dica pode precisar da contradição (D114) | `tool/e2e/upgrade.py` |
| D128 | Grupo "Sobre" no fim das configurações, com as licenças das bibliotecas na página pronta do Flutter (`showLicensePage`) | As licenças BSD e MIT pedem o aviso junto do app; a lista do Flutter se atualiza sozinha com as dependências | `SettingsScreen` |
| D129 | Material da Play Store em `docs/loja`: textos, política de privacidade, imagens, regras do Google com links e lista do que falta. As imagens saem de `tool/store/build.sh`, com as telas de verdade. O ícone de 512 usa a Roboto do Flutter; o do app usa a Noto Sans | Revisar tudo antes de criar a conta, e regerar quando uma tela mudar | `docs/loja`, `tool/store` |

## v1.2.0

O plano completo, com as opções comparadas, está em [PLANO_1.2.0.md](PLANO_1.2.0.md).

| # | Decisão | Motivo | Onde |
|---|---|---|---|
| D130 | Estatísticas, desafio diário e duelo entram no escopo. Rede, contas, ranking, sequências de dias e notificações continuam fora. Revê a parte da D92 que recusava estatísticas | Pedido na pesquisa com jogadores; os princípios do PRD continuam valendo | `PRD.md`, RF18 a RF20 e RNF12 |
| D131 | A gravação atômica, a fila e a cópia do arquivo ilegível saem de `FileGameRepository` para `JsonFileStore`, que cada arquivo novo reutiliza. O `saved_game.json` continua igual, byte a byte | Estatísticas, diário e duelo precisam da mesma segurança, e cada um fica no seu arquivo. Um teste compara com um arquivo gravado pelo código da v1.1.0 | `JsonFileStore`, `saved_game_bytes_test` |
| D132 | Estatísticas em `stats.json`, só com totais por nível: concluídas, soma dos tempos e melhor tempo. Partida com dica conta como concluída, mas fica fora dos tempos | Responde ao que foi pedido sem virar histórico. Com dicas sem limite, uma partida resolvida só com elas bateria o recorde | `GameStats`, `StatsCodec` |
| D133 | A partida é contada **antes** de o salvamento ser apagado, e o arquivo guarda as pistas das 8 últimas contadas. Uma partida nova espera esse fim | Se o app morrer no meio, a partida volta em vez de sumir, e concluí-la de novo não conta duas vezes. O arquivo da partida não precisou mudar | `CompleteGame`, `GameStats.recent`, `GameController.startNew` |
| D134 | `stats.json` ilegível vira `stats.unreadable.json`, a contagem recomeça e a tela avisa uma vez. Se só a leitura falhar, nada é gravado por cima. Bytes que não são UTF-8 contam como arquivo ilegível, inclusive na partida salva | Um problema nas estatísticas não pode afetar a partida nem apagar números que ainda estão no disco | `JsonFileStore`, `FileStatsRepository`, `OpenStats` |
| D135 | Tela de estatísticas aberta por um ícone ao lado das configurações, em blocos por nível, sem gráfico nem comparação. Só é lida ao abrir a tela. Os botões do diário e do duelo entram com os seus modos | Informação só para quem procura; blocos cabem com fonte 2x e são lidos em ordem pelo leitor de tela. Quem só quer jogar não ganha nenhum passo | `StatsScreen`, `HomeScreen` |
| D136 | O teste de atualização no emulador parte da v1.0.1 e da v1.1.0. Também confere que o arquivo da partida não mudou nem um byte ao atualizar e abrir, e que a partida terminada com dicas conta sem entrar nos tempos | Amplia a D127 para quem está na versão atual | `tool/e2e/upgrade.py`, `e2e.yml` |
| D137 | A abertura da versão publicada e da nova é medida no mesmo emulador, 10 vezes cada, em blocos alternados. O teste mostra os tempos, mas não reprova por eles | O emulador do CI varia demais para um limite fixo; a decisão continua sendo do A34 | `tool/e2e/startup.py` |
| D138 | Uma partida separada da normal (diário e, depois, duelo) roda num escopo próprio do Riverpod, com controlador e arquivo próprios. Ao sair, o controlador grava a jogada que ainda esperava os 400 ms | As telas de jogo são as mesmas, e uma partida não alcança a outra | `GameScope`, `isolatedGame`, `GameController.build` |
| D139 | O tabuleiro do dia sai de data × 4 + nível, com sorteio próprio (sfc32) e embaralhamento próprio, sem o `Random` do Dart. Também sai daí o teto de 3,8 do Difícil | A sequência do SDK pode mudar entre versões. Com tabuleiros fixos nos testes, uma mudança no gerador vira escolha consciente. As partidas normais com a mesma semente não mudaram | `StableRandom`, `EngineDailySource`, `daily_reference.dart` |
| D140 | Todas as datas até 2035 são geradas e conferidas por um programa compilado, num trabalho à parte do CI; os testes comuns conferem referências e uma amostra | São mais de 13 mil tabuleiros: dentro dos testes, cada rodada levaria minutos a mais | `tool/daily/check_dates.dart`, `ci.yml` |
| D141 | O primeiro dia do desafio é 1º de dezembro de 2026. Se a v1.2.0 sair em outro mês, basta mudar `DailyDate.first`: o `release.yml` falha antes de gerar os pacotes se o mês for outro. Nas versões seguintes, ele falha se o dia mudar | Dias passados abrem a partir do mês do lançamento, que ainda não tem data | `DailyDate.first`, `check_first_day.py` |
| D142 | Dias concluídos em `daily.json`, um bit por nível, e cada partida em `daily/<data>-<nível>.json`, no formato da normal. Ao concluir: conta nas estatísticas, marca o dia e só então apaga a partida. Sem a marca, a partida fica. Arquivo ilegível vira cópia, as marcas recomeçam e o calendário avisa uma vez, como na D134 | Um dia não apaga o outro nem a partida normal. Se o app morrer no meio, a partida volta e não conta duas vezes | `FileDailyRepository`, `CompleteGame`, `file_daily_repository_test` |
| D143 | Um nível concluído não reabre. Dias futuros ficam desligados, e os meses vão do lançamento ao atual. Data do celular antes do primeiro desafio mostra só um aviso | Um tabuleiro por data e nível, sem repetir nas estatísticas. Mudar a data não apaga nada | `OpenDailyPuzzle`, `DailyScreen` |
| D144 | O calendário só marca o que foi concluído. Nenhum texto fala de sequência, recorde ou dias perdidos, e um teste varre os dois idiomas | Princípio de pouca gamificação do PRD | `DailyScreen`, `daily_screen_test` |
| D145 | No diário, o tempo começa quando o tabuleiro aparece, sem tocar em "Continuar". O nível e a data ficam no alto do jogo, e a conclusão volta ao calendário | A pessoa acabou de escolher o tabuleiro: outra tela no caminho seria um passo a mais | `GamePlace.startsRunning`, `GameScreen`, `CompletionScreen` |
| D146 | O teste no celular (tempo do diário, tabuleiros fixos e leitor `zxing-android-embedded`) fica só no Sudoku Teste, com Activity e manifesto próprios em `android/app/src/teste`. O verificador do oficial recusa um pacote com a tela, a biblioteca ou a câmera | Experimentar a biblioteca no A34 antes de ela entrar no app oficial | `device_check.dart`, `TesteActivity`, `check_official.py` |
| D147 | Uma versão de 32 bits do Sudoku Teste, com outro ID, para conferir os tabuleiros fixos no mesmo celular | O APK comum roda em 64 bits no A34 | `teste.yml`, propriedade `teste32` |

### Cobertura da PRD

| Requisito | Onde | Verificado por |
|---|---|---|
| RF01 tela inicial com níveis | `HomeScreen` | `home_screen_test` |
| RF02 quatro níveis, solução única | `Generator`, `EnginePuzzleGenerator` | `generator_test`, `engine_puzzle_generator_test` |
| RF03 tabuleiro com pistas fixas | `BoardPainter`, `Board.fromGivens` | `game_screen_test` ("pista não muda") |
| RF04 caneta | `PlaceNumber` | `game_screen_test` |
| RF05, RF09a borracha | `EraseEntry` | `usecases_test`, `game_screen_test` |
| RF06 desfazer e refazer sem limite | `UndoMove`, `RedoMove` | `usecases_test`, `game_screen_test` |
| RF07, RF07a destaques | `BoardPainter.backgroundFor`, `GameState.highlightNumber` | `game_screen_test` |
| RF07b ocultar tecla completa | `NumberPad`, `GameSession.isNumberComplete` | `game_screen_test` |
| RF08 dica sem limite | `RequestHint` | `usecases_test`, `completion_flow_test` |
| RF09 rascunho | `ToggleNote` | `game_screen_test` |
| RF09b preencher anotações | `FillNotes` | `usecases_test`, `game_screen_test` |
| RF10 erros | `PlaceNumber`, `_MistakesLabel` | `game_screen_test` (D73) |
| RF11 cronômetro opcional, pausa ao sair | `GameController`, `ElapsedText` | `game_screen_test` |
| RF12 salvamento e Continuar | `FileGameRepository`, `GameController` | `file_game_repository_test`, `home_screen_test` |
| RF13 conclusão | `CompletionScreen` | `completion_flow_test` |
| RF14 sem pontuação | — (não existe no código) | revisão |
| RF15 configurações | `SettingsScreen` | `settings_screen_test` |
| RF16 confirmação de descarte | `confirmDiscard` | `home_screen_test` |
| RF17 pt e en | `SudokuApp.resolveLocale` | `unit_test`, `settings_screen_test` |
| RF18 estatísticas | `GameStats`, `CompleteGame`, `StatsScreen` | `game_stats_test`, `file_stats_repository_test`, `stats_screen_test` |
| RF19 desafio diário | `EngineDailySource`, `OpenDailyPuzzle`, `FileDailyRepository`, `DailyScreen` | `engine_daily_source_test`, `daily_date_test`, `file_daily_repository_test`, `daily_screen_test`, `check_dates.dart` |
| RNF01–RNF04 sem anúncios, login, rede ou compras | dependências e manifesto | CI (sem `INTERNET`) e revisão do `pubspec.yaml` |
| RNF05 desempenho | geração em `Isolate.run`, < 12 ms no PC | **não medido em aparelho** |
| RNF06 tamanho | D71 | APK universal 50 MB; separados não medidos |
| RNF07 nada sai do aparelho | manifesto, backup desligado | CI |
| RNF08 acessibilidade | D62, D75 | `large_text_test`, teste de contraste em `unit_test` |
| RNF09 poucos toques | fluxos das telas | revisão |
| RNF10 textos traduzíveis | ARB | revisão (nenhum texto fixo nas telas) |
| RNF11 Android 8+ | `minSdk 26` | **build no CI; não testado em aparelho com Android 8** |
