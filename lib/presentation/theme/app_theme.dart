import 'package:material_ui/material_ui.dart';
import 'package:sudoku/presentation/theme/dynamic_tokens.dart';
import 'package:sudoku/presentation/theme/sudoku_tokens.dart';

/// Monta o [ThemeData] a partir dos tokens. Os componentes Material só
/// herdam cores daqui; as telas leem [SudokuTokens] diretamente.
abstract final class AppTheme {
  /// Com [seed], as cores saem dela em vez da paleta do app.
  static ThemeData light({Color? seed}) => _build(
    seed == null ? SudokuTokens.light : dynamicTokens(seed, Brightness.light),
    Brightness.light,
  );

  static ThemeData dark({Color? seed}) => _build(
    seed == null ? SudokuTokens.dark : dynamicTokens(seed, Brightness.dark),
    Brightness.dark,
  );

  static ThemeData _build(SudokuTokens t, Brightness brightness) {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: t.accent,
      onPrimary: t.onAccent,
      secondary: t.ink,
      onSecondary: t.surface,
      error: t.error,
      onError: t.surface,
      surface: t.surface,
      onSurface: t.ink,
      surfaceContainerHighest: t.surfaceRaised,
      onSurfaceVariant: t.inkMuted,
      outline: t.lineSoft,
    );
    final textTheme = Typography.material2021().black.apply(
      bodyColor: t.ink,
      displayColor: t.ink,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      // As telas de referência usam surface-raised como fundo e surface nos
      // cards, no tabuleiro e no teclado.
      scaffoldBackgroundColor: t.surfaceRaised,
      textTheme: textTheme,
      extensions: [t],
      splashFactory: InkSparkle.splashFactory,
      dialogTheme: DialogThemeData(
        backgroundColor: t.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(SudokuTokens.radiusLg),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? t.surface : t.inkMuted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? t.ink : t.surface,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? t.ink : t.inkMuted,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: t.ink,
        contentTextStyle: SudokuTokens.body.copyWith(color: t.surface),
        actionTextColor: t.surface,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
