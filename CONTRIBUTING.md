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
| Mudar o formato da partida salva | `lib/data/codecs` (suba o `schemaVersion` e trate o formato antigo) |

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
confere que a permissão de internet não entrou por alguma dependência.

## O que fica de fora

O [PRD](docs/PRD.md) define o app como um Sudoku simples, offline e sem
distrações. Por isso, estas propostas não entram sem antes mudar o PRD:

- anúncios, login, analytics, compras ou qualquer acesso à rede;
- pontuação, estatísticas, conquistas ou rankings;
- tutorial ou telas intermediárias;
- ocultar o tabuleiro na pausa (o PRD pede o tabuleiro esmaecido).

## Ideias e pendências

Itens levantados em revisões anteriores (perfis de usuário novo, jogador
experiente, designer, arquiteto, especialista no motor e QA) que ainda não foram
feitos. Bons pontos de partida para uma contribuição:

**Adiados**

- Guardar o histórico de jogadas como diferenças, e não como tabuleiros
  inteiros, e gravar fora da thread da interface. O custo atual só aparece em
  partidas com milhares de jogadas.
- Levar as regras de conclusão da partida para um caso de uso próprio.
- Ancorar os níveis na parte de baixo da tela inicial, mais perto do polegar.
- Linhas finas do tabuleiro com contraste de 3:1 sem pesar a grade (as linhas
  grossas, dos blocos, já passam).
- Navegação por linha ou bloco no leitor de tela.

**Ideias**

- Contador de quantas vezes cada número ainda falta, em cada tecla.
- Botão para preencher todas as anotações de uma vez.
- Destacar conflitos (o mesmo número repetido na linha, coluna ou bloco),
  separado da checagem contra a solução.
- Dica em dois passos: primeiro a técnica e a região, depois o valor.
- Mostrar o tabuleiro resolvido na tela de conclusão.
- Modo "número primeiro": escolher o número e depois tocar nas casas.
- Animar a entrada do número, respeitando a opção de reduzir animações.
- Cores dinâmicas do Material You como opção (exige rever todos os contrastes).
- Um relógio injetável no lugar do `Stopwatch`, para testar o tempo sem `FakeAsync`.
- Testes de integração num emulador no CI.

**Ainda não medido num aparelho:** tempo de geração do Especialista, tempo até o
primeiro quadro e uso com TalkBack. Relatos com o modelo do celular ajudam muito.

## Para mantenedores: releases

Uma tag `vX.Y.Z` dispara o [release.yml](.github/workflows/release.yml), que:

1. roda o CI completo;
2. gera os APKs `arm64-v8a` e `armeabi-v7a` e o AAB, assinados com a chave dos
   GitHub Secrets (a versão vem da tag e o número de build, do número da
   execução);
3. confere que nada saiu assinado com a chave de debug;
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
`keyPassword`. Sem esse arquivo, o build de release usa a chave de debug.
