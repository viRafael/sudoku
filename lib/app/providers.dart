import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sudoku/data/repositories/file_game_repository.dart';
import 'package:sudoku/data/repositories/prefs_settings_repository.dart';
import 'package:sudoku/data/services/engine_puzzle_generator.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/entities/settings.dart';
import 'package:sudoku/domain/repositories/game_repository.dart';
import 'package:sudoku/domain/repositories/settings_repository.dart';
import 'package:sudoku/domain/services/puzzle_generator.dart';
import 'package:sudoku/presentation/feedback_service.dart';

// Injeção de dependências. As implementações concretas entram aqui; o
// domínio só conhece as interfaces (inversão de dependência). Os testes
// substituem estes provedores por falsos.

/// Preenchido no `main` com a instância já aberta.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('sobrescrito no main'),
);

/// Diretório de documentos do app, preenchido no `main`.
final documentsDirectoryProvider = Provider<Directory>(
  (ref) => throw UnimplementedError('sobrescrito no main'),
);

final gameRepositoryProvider = Provider<GameRepository>(
  (ref) => FileGameRepository(ref.watch(documentsDirectoryProvider)),
);

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => PrefsSettingsRepository(ref.watch(sharedPreferencesProvider)),
);

final puzzleGeneratorProvider = Provider<PuzzleGenerator>(
  (ref) => const EnginePuzzleGenerator(),
);

final feedbackServiceProvider = Provider<FeedbackService>(
  (ref) => const FeedbackService(),
);

/// Configurações lidas antes do primeiro quadro.
final initialSettingsProvider = Provider<Settings>((ref) => Settings.defaults);

/// Partida salva encontrada ao abrir o app.
final initialGameProvider = Provider<GameSession?>((ref) => null);
