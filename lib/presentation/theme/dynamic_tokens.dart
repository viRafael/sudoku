import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:sudoku/presentation/theme/sudoku_tokens.dart';

/// Contraste entre duas cores opacas, como a WCAG define (1 a 21).
double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

/// Tokens com as cores do papel de parede (#15).
///
/// A cor [seed] é qualquer uma, então nenhum par tem contraste garantido: cada
/// texto ou linha é escurecido ou clareado até atingir o mínimo sobre todos os
/// fundos em que aparece. Erro e conflito mantêm os tons próprios, porque a cor
/// deles tem significado.
SudokuTokens dynamicTokens(Color seed, Brightness brightness) {
  final base = brightness == Brightness.light
      ? SudokuTokens.light
      : SudokuTokens.dark;
  final s = ColorScheme.fromSeed(seedColor: seed, brightness: brightness);
  final isLight = brightness == Brightness.light;
  final surface = isLight ? s.surfaceContainerLowest : s.surfaceContainer;
  final surfaceRaised = isLight ? s.surfaceContainer : s.surfaceContainerLowest;
  final highlight = isLight ? s.surfaceContainerHighest : s.surfaceBright;
  final sameNumber = s.tertiaryContainer;
  final selectedCell = s.inversePrimary;
  final cells = [surface, highlight, sameNumber, base.conflict];

  final ink = _legible(s.onSurface, [...cells, surfaceRaised], 4.6);
  final error = _legible(base.error, cells, 4.6);
  var inkEntry = _legible(s.primary, cells, 4.6);
  // Um papel de parede cinza ou vermelho confundiria a jogada com a pista ou
  // com o erro.
  if (!_distinct(inkEntry, ink) || !_distinct(inkEntry, error)) {
    inkEntry = _legible(base.inkEntry, cells, 4.6);
  }
  return SudokuTokens(
    surface: surface,
    surfaceRaised: surfaceRaised,
    ink: ink,
    inkMuted: _legible(s.onSurfaceVariant, [surface, surfaceRaised], 4.6),
    lineSoft: s.outlineVariant,
    accent: s.primary,
    onAccent: _legible(s.onPrimary, [s.primary], 4.6),
    selectedCell: selectedCell,
    onSelectedCell: _legible(s.onSurface, [selectedCell], 4.6),
    highlight: highlight,
    accentSoft: s.primaryContainer,
    error: error,
    sameNumber: sameNumber,
    inkEntry: inkEntry,
    inkEntryOnSelected: _legible(inkEntry, [selectedCell], 4.6),
    errorOnSelected: _legible(base.errorOnSelected, [selectedCell], 4.6),
    gridLine: _legible(s.outline, [surface], 3.1),
    conflict: base.conflict,
  );
}

/// [color] escurecida ou clareada o mínimo para ter contraste [min] com todos
/// os [backgrounds]. Se nem preto nem branco bastar, fica o melhor dos dois.
Color _legible(Color color, List<Color> backgrounds, double min) {
  double worst(Color c) =>
      backgrounds.map((b) => contrastRatio(c, b)).reduce(math.min);
  const black = Color(0xFF000000);
  const white = Color(0xFFFFFFFF);
  final target = worst(black) >= worst(white) ? black : white;
  for (var step = 0; step < 20; step++) {
    final c = Color.lerp(color, target, step / 20)!;
    if (worst(c) >= min) return c;
  }
  return target;
}

/// As duas cores são diferentes a olho nu.
bool _distinct(Color a, Color b) {
  final d = [a.r - b.r, a.g - b.g, a.b - b.b];
  return math.sqrt(d.fold<double>(0, (s, x) => s + x * x)) > 0.25;
}
