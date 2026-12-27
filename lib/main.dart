import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sudoku/app/app.dart';
import 'package:sudoku/app/providers.dart';
import 'package:sudoku/data/repositories/file_daily_repository.dart';
import 'package:sudoku/data/repositories/file_duel_repository.dart';
import 'package:sudoku/data/repositories/file_game_repository.dart';
import 'package:sudoku/data/repositories/file_mode_repository.dart';
import 'package:sudoku/data/repositories/file_stats_repository.dart';
import 'package:sudoku/data/repositories/prefs_settings_repository.dart';
import 'package:sudoku/domain/usecases/load_settings.dart';
import 'package:sudoku/domain/usecases/resume_saved_game.dart';

Future<void> main() async => runApp(
  ProviderScope(overrides: await loadOverrides(), child: const SudokuApp()),
);

/// Prepara o Flutter e lê a partida e as configurações salvas.
Future<List<Override>> loadOverrides() async {
  WidgetsFlutterBinding.ensureInitialized();
  // O Flutter só lista as licenças dos pacotes Dart. Lida ao abrir a tela.
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'ZXing',
      'zxing-android-embedded',
    ], await rootBundle.loadString('assets/licenses/apache-2.0.txt'));
  });
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  final (prefs, documents) = await (
    SharedPreferences.getInstance(),
    getApplicationDocumentsDirectory(),
  ).wait;

  // Os mesmos repositórios servem à leitura inicial e ao app (D88).
  final games = FileGameRepository(documents);
  final settingsRepository = PrefsSettingsRepository(prefs);
  final (settings, saved, wallpaperColor) = await (
    LoadSettings(settingsRepository)(),
    ResumeSavedGame(games)(),
    _wallpaperColor(),
  ).wait;

  return appOverrides(
    games: games,
    settingsRepository: settingsRepository,
    // Só são lidos ao concluir uma partida ou abrir as telas deles, e os
    // duelos depois do primeiro quadro: não atrasam a abertura.
    stats: FileStatsRepository(documents),
    daily: FileDailyRepository(documents),
    duels: FileDuelRepository(documents),
    modes: FileModeRepository(documents),
    settings: settings,
    saved: saved,
    wallpaperColor: wallpaperColor,
  );
}

/// Cor de destaque do Material You, no Android 12 ou mais novo. Sem ela, ou se
/// a leitura falhar, o app segue com a paleta própria.
Future<Color?> _wallpaperColor() async {
  try {
    final palette = await DynamicColorPlugin.getCorePalette();
    return palette == null ? null : Color(palette.primary.get(40));
  } on PlatformException {
    return null;
  }
}
