import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sudoku/app/app.dart';
import 'package:sudoku/app/providers.dart';
import 'package:sudoku/domain/usecases/load_settings.dart';
import 'package:sudoku/domain/usecases/resume_saved_game.dart';
import 'package:sudoku/presentation/di.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  final (prefs, documents) = await (
    SharedPreferences.getInstance(),
    getApplicationDocumentsDirectory(),
  ).wait;

  // Um contêiner só: a leitura inicial usa os mesmos repositórios que o app
  // (uma única fila de gravação do arquivo da partida).
  final base = ProviderContainer(
    overrides: appOverrides(prefs: prefs, documents: documents),
  );
  final (settings, saved) = await (
    LoadSettings(base.read(settingsRepositoryProvider))(),
    ResumeSavedGame(base.read(gameRepositoryProvider))(),
  ).wait;
  final container = ProviderContainer(
    parent: base,
    overrides: [
      initialSettingsProvider.overrideWithValue(settings),
      initialGameProvider.overrideWithValue(saved),
    ],
  );

  runApp(
    UncontrolledProviderScope(container: container, child: const SudokuApp()),
  );
}
