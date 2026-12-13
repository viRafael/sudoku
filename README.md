# Sudoku

[![CI](https://github.com/viRafael/sudoku/actions/workflows/ci.yml/badge.svg)](https://github.com/viRafael/sudoku/actions/workflows/ci.yml)
[![Licença: MIT](https://img.shields.io/badge/licen%C3%A7a-MIT-blue.svg)](LICENSE)

Sudoku clássico 9×9 para Android, feito em Flutter. Sem anúncios, sem login, sem
analytics, sem compras e sem rede: o app não pede nem a permissão de internet.

- Quatro níveis: Fácil, Médio, Difícil e Especialista, sempre com solução única.
- Lápis, borracha, dicas e desfazer/refazer sem limite.
- Partida salva automaticamente; tema claro e escuro; português e inglês.

Requisitos completos em [docs/PRD.md](docs/PRD.md). Decisões tomadas durante a
implementação em [docs/DECISOES.md](docs/DECISOES.md).

<p>
  <img src="docs/screenshots/home_light.png" width="200" alt="Tela inicial">
  <img src="docs/screenshots/game_light.png" width="200" alt="Tela de jogo">
  <img src="docs/screenshots/game_dark.png" width="200" alt="Tela de jogo no tema escuro">
</p>

## Estrutura

```
lib/
  app/            raiz do app, rotas (go_router) e ligação das implementações (Riverpod)
  presentation/   telas, tabuleiro (CustomPainter), controladores, tema e os provedores
                  das interfaces (di.dart)
  domain/         entidades imutáveis, casos de uso e interfaces de repositório (Dart puro)
  data/           partida em JSON, configurações em shared_preferences, gerador em Isolate
  l10n/           textos em inglês e português (ARB)
packages/
  sudoku_engine/  gerador, solver em bitmask e verificação de unicidade (Dart puro)
```

As dependências apontam para dentro: a apresentação depende do domínio, os dados
implementam as interfaces do domínio, e nem o domínio nem o motor importam Flutter.
Só `app/` e `main.dart` conhecem `data/`; `test/architecture_test.dart` confere.

## Requisitos para desenvolver

- Flutter 3.50.3 (stable), com Dart 3.14
- Para gerar APK localmente: JDK 17 e Android SDK (o CI já gera)

## Comandos

```bash
flutter pub get                      # também gera as traduções
dart format --set-exit-if-changed .
flutter analyze --fatal-infos
flutter test                         # app: domínio, dados e widgets
(cd packages/sudoku_engine && dart test)
flutter run                          # com um celular ou emulador conectado
```

## CI e releases

- **A cada push e pull request** ([ci.yml](.github/workflows/ci.yml)): formatação,
  `flutter analyze --fatal-infos`, testes do app e do motor, cobertura mínima de 90%
  no motor e no domínio e de 85% nos dados, e um build de release do APK (assinado com a chave de
  debug, só para validar), que também confere a ausência da permissão `INTERNET`.
- **A cada tag `v*.*.*`** ([release.yml](.github/workflows/release.yml)): roda o
  CI, gera APK e AAB assinados com a chave dos GitHub Secrets e publica uma
  release com o AAB e dois APKs: `arm64-v8a` (celulares atuais) e
  `armeabi-v7a` (celulares antigos de 32 bits). Não há APK universal: o número de
  versão dele não combinaria com o dos APKs separados. A versão vem da tag
  (`v1.2.0` → `1.2.0`) e o número de build, do número da execução.
- As actions são fixadas por SHA e o Dependabot propõe as atualizações. Os segredos
  de assinatura só aparecem nos dois passos que os usam.

### Assinatura

A chave de upload nunca entra no repositório (`*.jks`, `*.keystore` e
`key.properties` estão no `.gitignore`). Para criar a chave e cadastrar os
secrets, uma única vez:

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

Guarde uma cópia de segurança do `.jks` e das senhas fora do computador: sem
eles não é possível publicar atualizações do app na Play Store.

Para gerar uma release:

```bash
git tag v1.0.0 && git push origin v1.0.0
```

Para assinar localmente, crie `android/key.properties` (fora do Git) com
`storeFile` (caminho relativo a `android/app`), `storePassword`, `keyAlias` e
`keyPassword`.

## Licença

MIT. Veja [LICENSE](LICENSE).
