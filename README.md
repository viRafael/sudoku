# Sudoku

Sudoku clássico 9×9 para Android, feito em Flutter. Sem anúncios, sem login, sem
analytics, sem compras e sem rede: o app não pede nem a permissão de internet.

- Quatro níveis: Fácil, Médio, Difícil e Especialista, sempre com solução única.
- Lápis, borracha, dicas e desfazer/refazer sem limite.
- Partida salva automaticamente; tema claro e escuro; português e inglês.

Requisitos completos em [docs/PRD.md](docs/PRD.md). Decisões tomadas durante a
implementação em [docs/DECISOES.md](docs/DECISOES.md).

## Requisitos para desenvolver

- Flutter 3.50.3 (stable), com Dart 3.14
- Para gerar APK localmente: JDK 17 e Android SDK (o CI já gera)

## Comandos

```bash
flutter pub get
dart format --set-exit-if-changed .
flutter analyze
flutter test
```

## Licença

MIT. Veja [LICENSE](LICENSE).
