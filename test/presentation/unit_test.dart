import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/app/app.dart';
import 'package:sudoku/domain/entities/hint_clue.dart';
import 'package:sudoku/l10n/generated/app_localizations.dart';
import 'package:sudoku/presentation/formatting.dart';
import 'package:sudoku/presentation/theme/dynamic_tokens.dart';
import 'package:sudoku/presentation/theme/sudoku_tokens.dart';
import 'package:sudoku/presentation/widgets/board_painter.dart';

/// Todos os pares de cor que aparecem nas telas têm contraste suficiente.
void expectLegible(SudokuTokens t, {String? reason}) {
  expect(
    contrastRatio(t.onSelectedCell, t.selectedCell),
    greaterThan(4.5),
    reason: reason,
  );
  expect(contrastRatio(t.ink, t.surface), greaterThan(4.5), reason: reason);
  expect(
    contrastRatio(t.inkMuted, t.surface),
    greaterThan(4.5),
    reason: reason,
  );
  expect(contrastRatio(t.error, t.surface), greaterThan(4.5), reason: reason);
  expect(contrastRatio(t.onAccent, t.accent), greaterThan(4.5), reason: reason);
  // Linhas finas da grade (WCAG 1.4.11, elementos gráficos).
  expect(contrastRatio(t.gridLine, t.surface), greaterThan(3), reason: reason);
  // Números do tabuleiro (texto grande, mínimo 3:1) sobre todos os
  // fundos de célula.
  for (final bg in [t.surface, t.highlight, t.sameNumber, t.conflict]) {
    expect(contrastRatio(t.ink, bg), greaterThan(4.5), reason: reason);
    expect(contrastRatio(t.inkEntry, bg), greaterThan(4.5), reason: reason);
    expect(contrastRatio(t.error, bg), greaterThan(4), reason: reason);
  }
  expect(
    contrastRatio(t.inkEntryOnSelected, t.selectedCell),
    greaterThan(3),
    reason: reason,
  );
  expect(
    contrastRatio(t.errorOnSelected, t.selectedCell),
    greaterThan(4.5),
    reason: reason,
  );
  // Pistas e números do jogador se distinguem.
  expect(t.inkEntry, isNot(t.ink), reason: reason);
  // Elevação: cards (surface) mais claros que a página nos dois temas.
  final up = t.surface.computeLuminance() > t.surfaceRaised.computeLuminance();
  expect(up, isTrue, reason: reason);
}

void main() {
  test('cellAt converte a posição do toque em índice', () {
    const size = Size(360, 360);
    expect(BoardPainter.cellAt(const Offset(1, 1), size), 0);
    expect(BoardPainter.cellAt(const Offset(359, 1), size), 8);
    expect(BoardPainter.cellAt(const Offset(1, 359), size), 72);
    expect(BoardPainter.cellAt(const Offset(180, 180), size), 40);
    expect(BoardPainter.cellAt(const Offset(-1, 10), size), isNull);
    expect(BoardPainter.cellAt(const Offset(10, 360), size), isNull);
  });

  test('toda técnica da dica tem nome nos dois idiomas', () {
    for (final locale in const [Locale('en'), Locale('pt', 'BR')]) {
      final l = lookupAppLocalizations(locale);
      for (final t in HintTechnique.values) {
        expect(l.hintTechnique(t.name), isNotEmpty, reason: '$locale $t');
      }
    }
    final l = lookupAppLocalizations(const Locale('pt', 'BR'));
    String at(int unit) => describeClue(
      l,
      HintClue(technique: HintTechnique.pointing, unit: unit, cell: 0),
    );
    expect(at(2), 'Pointing: olhe a linha 3');
    expect(at(13), 'Pointing: olhe a coluna 5');
    expect(at(21), 'Pointing: olhe o bloco 4');
  });

  test('formatElapsed', () {
    expect(formatElapsed(Duration.zero), '00:00');
    expect(formatElapsed(const Duration(minutes: 4, seconds: 12)), '04:12');
    expect(
      formatElapsed(const Duration(hours: 1, minutes: 2, seconds: 3)),
      '1:02:03',
    );
  });

  test('idioma: português para qualquer pt, inglês nos demais', () {
    Locale r(List<Locale> l) => SudokuApp.resolveLocale(l, const []);
    expect(r(const [Locale('pt', 'PT')]), const Locale('pt', 'BR'));
    expect(r(const [Locale('pt', 'BR')]), const Locale('pt', 'BR'));
    expect(r(const [Locale('fr'), Locale('en', 'US')]), const Locale('en'));
    expect(r(const [Locale('de')]), const Locale('en'));
    expect(r(const []), const Locale('en'));
  });

  test('tokens: interpolação entre temas e copyWith', () {
    const light = SudokuTokens.light;
    const dark = SudokuTokens.dark;
    expect(light.lerp(dark, 0).ink, light.ink);
    expect(light.lerp(dark, 1).ink, dark.ink);
    expect(light.lerp(null, 0.5), same(light));
    expect(light.copyWith(ink: dark.ink).ink, dark.ink);
    expect(light.copyWith().surface, light.surface);
  });

  test('texto sobre a célula selecionada é escuro nos dois temas', () {
    [SudokuTokens.light, SudokuTokens.dark].forEach(expectLegible);
  });

  test('cores do papel de parede mantêm o contraste, seja qual for a cor', () {
    final seeds = [
      for (var hue = 0; hue < 360; hue += 15)
        for (final (sat, light) in [(1.0, 0.5), (0.5, 0.3), (0.3, 0.8)])
          HSLColor.fromAHSL(1, hue.toDouble(), sat, light).toColor(),
      const Color(0xFF000000),
      const Color(0xFF808080),
      const Color(0xFFFFFFFF),
    ];
    for (final seed in seeds) {
      for (final b in Brightness.values) {
        expectLegible(dynamicTokens(seed, b), reason: '$seed $b');
      }
    }
  });
}
