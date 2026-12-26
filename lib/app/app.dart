import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/app/router.dart';
import 'package:sudoku/domain/entities/settings.dart';
import 'package:sudoku/l10n/generated/app_localizations.dart';
import 'package:sudoku/presentation/controllers/settings_controller.dart';
import 'package:sudoku/presentation/di.dart';
import 'package:sudoku/presentation/theme/app_theme.dart' as theme;

/// Raiz do app: tema, idioma e rotas conforme as configurações.
class SudokuApp extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsControllerProvider);
    final seed = settings.dynamicColors
        ? ref.watch(wallpaperColorProvider)
        : null;
    return MaterialApp.router(
      title: 'Sudoku',
      debugShowCheckedModeBanner: false,
      routerConfig: ref.watch(routerProvider),
      theme: theme.AppTheme.light(seed: seed),
      darkTheme: theme.AppTheme.dark(seed: seed),
      themeMode: switch (settings.theme) {
        AppTheme.light => ThemeMode.light,
        AppTheme.dark => ThemeMode.dark,
        AppTheme.system => ThemeMode.system,
      },
      locale: switch (settings.language) {
        AppLanguage.system => null,
        AppLanguage.portugueseBrazil => const Locale('pt', 'BR'),
        AppLanguage.english => const Locale('en'),
      },
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      localeListResolutionCallback: resolveLocale,
    );
  }

  /// Português para qualquer celular em português; inglês nos demais.
  static Locale resolveLocale(List<Locale>? preferred, Iterable<Locale> _) {
    for (final locale in preferred ?? const <Locale>[]) {
      if (locale.languageCode == 'pt') return const Locale('pt', 'BR');
      if (locale.languageCode == 'en') return const Locale('en');
    }
    return const Locale('en');
  }
}
