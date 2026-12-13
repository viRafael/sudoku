# Decisões de implementação

Registro das decisões tomadas durante a implementação, para revisão. Cada item
diz o que foi decidido, por quê, e o que mudar se você discordar. As decisões
fechadas antes do início (nome, idiomas, API 26, retrato, arquitetura etc.)
estão na PRD e não se repetem aqui.

## Etapa 1: projeto

| # | Decisão | Motivo | Para mudar |
|---|---|---|---|
| D01 | applicationId `io.github.virafael.sudoku` | Domínio reverso do GitHub Pages do dono do repositório; não muda depois de publicado | `android/app/build.gradle.kts` (namespace e applicationId) e a pasta do `MainActivity.kt` |
| D02 | Licença MIT | Repositório público sem licença fica com todos os direitos reservados | Trocar `LICENSE` |
| D03 | Flutter 3.50.3 stable (Dart 3.14), instalado em `~/development/flutter` | Versão estável mais recente; o CI usa a mesma | Mudar a versão no workflow e no README |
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
| D19 | Tempo de geração medido na JIT do PC: Fácil 0,5 ms, Médio 0,3 ms, Difícil 0,4 ms e Especialista 1 ms em média (máximo de 11 ms) | Muito abaixo do 1 s do RNF05. No celular deve ficar ordens de grandeza abaixo do limite, mas falta medir em aparelho real | — |
| D20 | Cobertura do motor: 96,8% das linhas (`coverage`) | Meta de 90% da PRD | — |
