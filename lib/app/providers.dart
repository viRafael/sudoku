import 'dart:io';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sudoku/data/repositories/file_game_repository.dart';
import 'package:sudoku/data/repositories/prefs_settings_repository.dart';
import 'package:sudoku/data/services/engine_puzzle_generator.dart';
import 'package:sudoku/presentation/di.dart';

/// Liga as interfaces de `presentation/di.dart` às implementações de `data`.
/// Só o `main` usa; os testes trocam por falsos.
List<Override> appOverrides({
  required SharedPreferences prefs,
  required Directory documents,
}) => [
  gameRepositoryProvider.overrideWithValue(FileGameRepository(documents)),
  settingsRepositoryProvider.overrideWithValue(PrefsSettingsRepository(prefs)),
  puzzleGeneratorProvider.overrideWithValue(const EnginePuzzleGenerator()),
];
