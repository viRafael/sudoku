import 'package:material_ui/material_ui.dart';

/// Tokens do sistema de design "Sudoku pessoal", como [ThemeExtension].
///
/// Única fonte de cores, espaçamentos, raios e estilos de texto do app. Os
/// valores vêm de `tokens.json` do sistema de design.
@immutable
class SudokuTokens extends ThemeExtension<SudokuTokens> {
  const new({
    required this.surface,
    required this.surfaceRaised,
    required this.ink,
    required this.inkMuted,
    required this.lineSoft,
    required this.accent,
    required this.onAccent,
    required this.selectedCell,
    required this.onSelectedCell,
    required this.highlight,
    required this.accentSoft,
    required this.error,
  });

  static const light = SudokuTokens(
    surface: Color(0xFFFAF8F5),
    surfaceRaised: Color(0xFFF1EDE7),
    ink: Color(0xFF1A1714),
    inkMuted: Color(0xFF5C554D),
    lineSoft: Color(0xFFCFC8BE),
    accent: Color(0xFFFF4800),
    onAccent: Color(0xFF1A1714),
    selectedCell: Color(0xFFD8BE8A),
    onSelectedCell: Color(0xFF1A1714),
    highlight: Color(0xFFEBE5DC),
    accentSoft: Color(0xFFFFD9C7),
    error: Color(0xFFC2310A),
  );

  static const dark = SudokuTokens(
    surface: Color(0xFF161412),
    surfaceRaised: Color(0xFF201D1A),
    ink: Color(0xFFF5F1EB),
    inkMuted: Color(0xFFB3ABA1),
    lineSoft: Color(0xFF3A342E),
    accent: Color(0xFFFF4800),
    onAccent: Color(0xFF161412),
    selectedCell: Color(0xFFD8BE8A),
    // selected-cell é igual nos dois temas; o texto sobre ela precisa ser
    // escuro também no tema escuro para manter o contraste.
    onSelectedCell: Color(0xFF1A1714),
    highlight: Color(0xFF2A2622),
    accentSoft: Color(0xFF5A2412),
    error: Color(0xFFFF7A50),
  );

  // Espaçamento.
  static const double space1 = 4;
  static const double space2 = 8;
  static const double space3 = 12;
  static const double space4 = 16;
  static const double space6 = 24;
  static const double space8 = 32;

  // Raios.
  static const double radiusSm = 4;
  static const double radiusMd = 12;
  static const double radiusLg = 20;

  /// Área mínima de toque (acessibilidade do sistema de design).
  static const double minTouch = 48;

  // Tipografia (fonte do sistema).
  static const boardNumber = TextStyle(
    fontSize: 28,
    height: 32 / 28,
    fontWeight: FontWeight.w600,
  );
  static const boardPencil = TextStyle(
    fontSize: 11,
    height: 12 / 11,
    fontWeight: FontWeight.w500,
  );
  static const title = TextStyle(
    fontSize: 20,
    height: 28 / 20,
    fontWeight: FontWeight.w600,
  );
  static const body = TextStyle(
    fontSize: 16,
    height: 24 / 16,
    fontWeight: FontWeight.w400,
  );
  static const button = TextStyle(
    fontSize: 16,
    height: 20 / 16,
    fontWeight: FontWeight.w600,
  );
  static const caption = TextStyle(
    fontSize: 13,
    height: 18 / 13,
    fontWeight: FontWeight.w400,
  );
  static const timer = TextStyle(
    fontSize: 15,
    height: 20 / 15,
    fontWeight: FontWeight.w500,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  final Color surface;
  final Color surfaceRaised;
  final Color ink;
  final Color inkMuted;
  final Color lineSoft;
  final Color accent;
  final Color onAccent;
  final Color selectedCell;
  final Color onSelectedCell;
  final Color highlight;
  final Color accentSoft;
  final Color error;

  static SudokuTokens of(BuildContext context) =>
      Theme.of(context).extension<SudokuTokens>()!;

  @override
  SudokuTokens copyWith({
    Color? surface,
    Color? surfaceRaised,
    Color? ink,
    Color? inkMuted,
    Color? lineSoft,
    Color? accent,
    Color? onAccent,
    Color? selectedCell,
    Color? onSelectedCell,
    Color? highlight,
    Color? accentSoft,
    Color? error,
  }) => SudokuTokens(
    surface: surface ?? this.surface,
    surfaceRaised: surfaceRaised ?? this.surfaceRaised,
    ink: ink ?? this.ink,
    inkMuted: inkMuted ?? this.inkMuted,
    lineSoft: lineSoft ?? this.lineSoft,
    accent: accent ?? this.accent,
    onAccent: onAccent ?? this.onAccent,
    selectedCell: selectedCell ?? this.selectedCell,
    onSelectedCell: onSelectedCell ?? this.onSelectedCell,
    highlight: highlight ?? this.highlight,
    accentSoft: accentSoft ?? this.accentSoft,
    error: error ?? this.error,
  );

  @override
  SudokuTokens lerp(covariant SudokuTokens? other, double t) {
    if (other == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return SudokuTokens(
      surface: c(surface, other.surface),
      surfaceRaised: c(surfaceRaised, other.surfaceRaised),
      ink: c(ink, other.ink),
      inkMuted: c(inkMuted, other.inkMuted),
      lineSoft: c(lineSoft, other.lineSoft),
      accent: c(accent, other.accent),
      onAccent: c(onAccent, other.onAccent),
      selectedCell: c(selectedCell, other.selectedCell),
      onSelectedCell: c(onSelectedCell, other.onSelectedCell),
      highlight: c(highlight, other.highlight),
      accentSoft: c(accentSoft, other.accentSoft),
      error: c(error, other.error),
    );
  }
}
