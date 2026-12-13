# Sudoku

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
  app/            raiz do app, rotas (go_router) e injeção de dependências (Riverpod)
  presentation/   telas, tabuleiro (CustomPainter), controladores e tema (ThemeExtension)
  domain/         entidades imutáveis, casos de uso e interfaces de repositório (Dart puro)
  data/           partida em JSON, configurações em shared_preferences, gerador em Isolate
  l10n/           textos em inglês e português (ARB)
packages/
  sudoku_engine/  gerador, solver em bitmask e verificação de unicidade (Dart puro)
```

As dependências apontam para dentro: a apresentação depende do domínio, os dados
implementam as interfaces do domínio, e nem o domínio nem o motor importam Flutter.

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

## Licença

MIT. Veja [LICENSE](LICENSE).
