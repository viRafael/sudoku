import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sudoku/app/app.dart';
import 'package:sudoku/app/providers.dart';
import 'package:sudoku/data/repositories/file_game_repository.dart';
import 'package:sudoku/data/repositories/prefs_settings_repository.dart';
import 'package:sudoku/domain/usecases/load_settings.dart';
import 'package:sudoku/domain/usecases/resume_saved_game.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  final (prefs, documents) = await (
    SharedPreferences.getInstance(),
    getApplicationDocumentsDirectory(),
  ).wait;

  // Os mesmos repositórios servem à leitura inicial e ao app (D88).
  final games = FileGameRepository(documents);
  final settingsRepository = PrefsSettingsRepository(prefs);
  final (settings, saved) = await (
    LoadSettings(settingsRepository)(),
    ResumeSavedGame(games)(),
  ).wait;

  runApp(
    ProviderScope(
      overrides: appOverrides(
        games: games,
        settingsRepository: settingsRepository,
        settings: settings,
        saved: saved,
      ),
      child: const SudokuApp(),
    ),
  );
}
