# Como contribuir

Obrigado por querer melhorar o Sudoku. Este guia mostra como preparar o
ambiente, onde fica cada coisa e o que o CI confere antes de aceitar uma
mudança.

Antes de começar algo grande, abra uma [issue](https://github.com/viRafael/sudoku/issues)
para combinar a ideia. O app tem um escopo fechado de propósito (veja
[O que fica de fora](#o-que-fica-de-fora)), e é chato descobrir isso depois de
ter escrito o código.

## Ambiente

| Ferramenta | Versão | Para quê |
|---|---|---|
| [Flutter](https://docs.flutter.dev/get-started/install) | **3.50.3 stable** (traz o Dart 3.14) | Tudo. O CI usa exatamente essa versão |
| JDK | 17 | Só para gerar APK localmente |
| Android SDK | o que o Flutter pedir | Só para gerar APK ou rodar num emulador |

Para analisar, testar e mexer nas telas, basta o Flutter. O APK pode ficar com o
CI, que gera um a cada push.

```bash
git clone https://github.com/viRafael/sudoku.git
cd sudoku
flutter pub get        # baixa as dependências e gera as traduções
flutter run            # com um celular (depuração USB ligada) ou emulador
```

`flutter doctor` diz o que falta para rodar no Android.

Ligue a trava de envio uma vez por clone. Antes de cada `git push`, ela confere
o que está saindo e recusa se a formatação, a análise (inclusive avisos) ou algum
teste falhar. Leva cerca de um minuto e meio; `tool/check.sh` faz o mesmo na
pasta de trabalho.

```bash
git config core.hooksPath .githooks
```

## Organização

```
lib/
  main.dart       cria os repositórios, lê a partida salva e sobe o app
  app/            raiz do app e ligação das implementações (appOverrides)
  presentation/   telas, tabuleiro (CustomPainter), controladores Riverpod, tema,
                  rotas (go_router) e os provedores das interfaces (di.dart)
  domain/         entidades imutáveis, casos de uso e interfaces de repositório
  data/           partida em JSON, configurações em shared_preferences, gerador em Isolate
  l10n/           textos (ARB) em inglês e português
packages/
  sudoku_engine/  gerador, solver e classificador de dificuldade, em Dart puro
test/             testes do app, espelhando lib/
integration_test/ fluxos completos num aparelho ou emulador
tool/e2e/         mata o processo ou atualiza o app e confere que a partida volta
tool/release/     confere que o pacote é o oficial, sem nada dos apps de teste
tool/store/       gera as imagens da Play Store (docs/loja/imagens)
tool/screenshots/ gera capturas de todas as telas (não roda no CI)
docs/             requisitos (PRD), decisões e as capturas usadas no README
```

### Regras de camada

As dependências apontam para dentro:

- `domain/` e `packages/sudoku_engine` são Dart puro: não importam Flutter nem
  `dart:io`.
- `presentation/` conhece `domain/`, nunca `data/` nem `app/`.
- `data/` implementa as interfaces de `domain/repositories` e `domain/services`.
- Só `main.dart` e `app/` conhecem `data/`.

`test/architecture_test.dart` falha se alguma regra for quebrada.

### Como uma jogada acontece

1. A tela chama o `GameController` (`presentation/controllers`), um `Notifier`
   do Riverpod.
2. O controlador chama um caso de uso de `domain/usecases` (por exemplo
   `PlaceNumber`), que devolve uma `GameSession` nova. As entidades são
   imutáveis.
3. O controlador publica o novo estado, a tela redesenha, e o salvamento
   acontece 400 ms depois da última ação (ou na hora, ao pausar ou sair).

### Onde mexer para…

| Quero… | Arquivos |
|---|---|
| Mudar as faixas de um nível | `lib/domain/entities/difficulty.dart` (pistas e nota de cada nível) |
| Mudar como os puzzles são gerados ou avaliados | `packages/sudoku_engine` (veja o [README do motor](packages/sudoku_engine/README.md)) |
| Mudar uma regra do jogo | o caso de uso em `lib/domain/usecases` |
| Mudar cores ou medidas | `lib/presentation/theme/sudoku_tokens.dart` |
| Mudar o desenho do tabuleiro | `lib/presentation/widgets/board_painter.dart` |
| Mudar um texto | `lib/l10n/app_en.arb` e `lib/l10n/app_pt.arb` |
| Mudar o formato da partida salva | `lib/data/codecs` (guarde um arquivo do formato atual em `test/fixtures`, suba o `schemaVersion` e trate o formato antigo) |

## Convenções

- **Lint estrito:** `very_good_analysis` com `strict-casts`, `strict-inference` e
  `strict-raw-types`. O CI roda `flutter analyze --fatal-infos`, então até um
  aviso informativo reprova.
- **Formatação:** `dart format .` antes de cada commit.
- **Material:** importe `package:material_ui/material_ui.dart`. No Flutter 3.50 o
  Material saiu do SDK.
- **Construtores:** o código usa a sintaxe nova do Dart 3.14 (`const new(...)`).
  Siga o estilo do arquivo em que estiver mexendo.
- **Textos:** nada de texto fixo nas telas. Toda string vai nos dois ARB. O
  `app_en.arb` é o modelo e leva a descrição (`@chave`). Depois de editar, rode
  `flutter pub get` para gerar o código em `lib/l10n/generated` (fora do Git).
- **Acessibilidade:** elementos interativos precisam de rótulo para o leitor de
  tela e área de toque de pelo menos 48 dp. Mudanças de cor precisam passar no
  teste de contraste em `test/presentation/unit_test.dart`.
- **Decisões:** se a mudança escolhe entre caminhos possíveis ou se afasta da
  PRD, registre em [docs/DECISOES.md](docs/DECISOES.md) com o motivo.
- **Commits:** mensagens curtas em português, no imperativo ou descritivas
  ("Dica escolhe uma célula dedutível").

## Testes

```bash
dart format --output=none --set-exit-if-changed .
flutter analyze --fatal-infos
flutter test                              # app: domínio, dados e telas
(cd packages/sudoku_engine && dart test)  # motor
```

O CI também exige cobertura mínima:

| Parte | Mínimo |
|---|---|
| `packages/sudoku_engine` | 90% |
| `lib/domain` | 90% |
| `lib/data` | 85% |

Para medir localmente, rode `flutter test --coverage` (gera
`coverage/lcov.info`) e, no motor, `dart run coverage:test_with_coverage`.

Os testes de tela usam o `test/support/app_harness.dart`, que monta o app com
repositórios falsos (`test/support/fakes.dart`) e um gerador determinístico.
Toda correção de bug deve vir com um teste que falhava antes dela.

### Medição num celular

`tool/bench` é um app à parte que mede a geração por nível: mediana, p95, máximo
e falhas. Instala ao lado do Sudoku, com outro ID.

```bash
ORG_GRADLE_PROJECT_medicao=true flutter build apk --release -t tool/bench/main.dart
```

O workflow "APK de medição" gera o mesmo APK, sob demanda.

### Sudoku Teste

`tool/hint_lab` é o app completo mais o botão "Partidas de teste", com uma
partida pronta para cada técnica da dica, e o botão "Teste no celular", que mede
o desafio diário, confere os tabuleiros fixos e abre o leitor de QR. Também
instala ao lado do Sudoku. O leitor e a permissão de câmera só existem nele.

```bash
ORG_GRADLE_PROJECT_teste=true flutter build apk --release -t tool/hint_lab/main.dart
```

Com `teste32` no lugar de `teste` e `--target-platform android-arm`, sai o
"Sudoku Teste 32", só com o código de 32 bits.

O workflow "APK de teste" gera os dois a cada push num branch `teste/…`.

### Testes no emulador

```bash
flutter test integration_test                       # fluxos completos
flutter build apk --debug
python3 tool/e2e/kill_and_resume.py build/app/outputs/flutter-apk/app-debug.apk
python3 tool/e2e/upgrade.py antigo.apk novo.apk     # atualização, com a mesma chave
```

Precisam de um aparelho ou emulador conectado, em inglês, e **apagam a partida
salva do app nele**. No CI rodam só na `main` e sob demanda (workflow
"Emulador"), porque levam vários minutos.

### Capturas de tela

```bash
flutter test tool/screenshots --update-goldens
```

Gera todas as telas, nos dois temas e idiomas, em `tool/screenshots/out` (fora
do Git). As imagens do README ficam em `docs/screenshots`: se a mudança altera
alguma tela, copie a captura correspondente para lá.

## Pull requests

1. Faça um fork e crie um branch a partir da `main`.
2. Faça a mudança com testes.
3. Confira localmente os comandos da seção [Testes](#testes).
4. Abra o PR dizendo o que muda e por quê. Se mexer em tela, inclua uma captura.

O CI roda em cada PR: formatação, análise, testes, cobertura e um build de
release do APK (assinado com a chave de debug, só para validar). O build também
confere que o pacote é o oficial: sem a permissão de internet e sem nada dos
apps de teste (`tool/release/check_official.py`).

## O que fica de fora

O [PRD](docs/PRD.md) define o app como um Sudoku simples, offline e sem
distrações. Por isso, estas propostas não entram sem antes mudar o PRD:

- anúncios, login, analytics, compras ou qualquer acesso à rede;
- pontuação, conquistas, rankings, sequências de dias ou notificações;
- tutorial ou telas intermediárias;
- ocultar o tabuleiro na pausa (o PRD pede o tabuleiro esmaecido).

## Ideias e pendências

As pendências e ideias para o app estão nas
[issues abertas](https://github.com/viRafael/sudoku/issues). Elas vieram de
revisões com seis perfis (usuário novo, jogador experiente, designer, arquiteto,
especialista no motor e QA) e cada uma diz onde mexer no código. As marcadas com
[`good first issue`](https://github.com/viRafael/sudoku/issues?q=is%3Aopen+label%3A%22good+first+issue%22)
são bons pontos de partida.

**Ainda não medido num aparelho:** [#18](https://github.com/viRafael/sudoku/issues/18) reúne o que falta conferir num
celular de verdade (tempo de geração, abertura, TalkBack). Relatos com o modelo
do celular ajudam muito.

## Para mantenedores: releases

Uma tag `vX.Y.Z` dispara o [release.yml](.github/workflows/release.yml), que:

1. roda o CI completo;
2. gera os APKs `arm64-v8a` e `armeabi-v7a` e o AAB, assinados com a chave dos
   GitHub Secrets (a versão vem da tag e o número de build, do número da
   execução; o AAB usa o mesmo número do APK `arm64-v8a`). Não renomeie o
   `release.yml`: a contagem de execuções recomeçaria;
3. confere que nada saiu assinado com a chave de debug nem traz partes dos apps
   de teste;
4. publica a release com notas geradas a partir dos commits.

```bash
git tag -a v1.1.0 -m "Sudoku 1.1.0"
git push origin v1.1.0
```

Não há APK universal: o número de versão dele não combinaria com o dos APKs por
arquitetura, e trocar de um para o outro falharia como downgrade.

As actions do GitHub ficam fixadas por SHA, e o Dependabot propõe as
atualizações uma vez por mês.

### Chave de assinatura

A chave nunca entra no repositório: `*.jks`, `*.keystore` e `key.properties`
estão no `.gitignore`. Ela é lida de quatro secrets do repositório:

| Secret | Conteúdo |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | o arquivo `.jks` em base64 |
| `ANDROID_KEYSTORE_PASSWORD` | a senha do arquivo |
| `ANDROID_KEY_ALIAS` | o nome da chave (`upload`) |
| `ANDROID_KEY_PASSWORD` | a senha da chave (no formato PKCS12, a mesma do arquivo) |

Para criar a chave e cadastrar os secrets, uma única vez:

```bash
keytool -genkeypair -v -keystore ~/sudoku-upload.jks -alias upload -keyalg RSA -keysize 4096 -validity 10000
```

```bash
base64 -w0 ~/sudoku-upload.jks | gh secret set ANDROID_KEYSTORE_BASE64 --repo viRafael/sudoku
```

```bash
gh secret set ANDROID_KEYSTORE_PASSWORD --repo viRafael/sudoku
```

```bash
gh secret set ANDROID_KEY_ALIAS --repo viRafael/sudoku --body upload
```

```bash
gh secret set ANDROID_KEY_PASSWORD --repo viRafael/sudoku
```

Guarde uma cópia do `.jks` e das senhas fora do computador. Sem elas, não dá
para publicar uma atualização que instale por cima da versão atual.

Para assinar localmente, crie `android/key.properties` (fora do Git) com
`storeFile` (caminho relativo a `android/app`), `storePassword`, `keyAlias` e
`keyPassword`. Sem esse arquivo, o build de release falha.

Para um APK de release só de teste, peça a chave de debug. Ele não instala por
cima do Sudoku oficial:

```bash
ORG_GRADLE_PROJECT_chaveDebug=true flutter build apk --release
```
