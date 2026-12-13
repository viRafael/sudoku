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
