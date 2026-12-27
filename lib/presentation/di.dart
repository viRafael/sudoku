import 'dart:ui' show Color;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/entities/settings.dart';
import 'package:sudoku/domain/repositories/daily_repository.dart';
import 'package:sudoku/domain/repositories/game_repository.dart';
import 'package:sudoku/domain/repositories/settings_repository.dart';
import 'package:sudoku/domain/repositories/stats_repository.dart';
import 'package:sudoku/domain/services/clock.dart';
import 'package:sudoku/domain/services/daily_puzzle_source.dart';
import 'package:sudoku/domain/services/puzzle_generator.dart';
import 'package:sudoku/domain/services/technique_finder.dart';
import 'package:sudoku/domain/services/today.dart';
import 'package:sudoku/presentation/feedback_service.dart';

// Dependências de que a apresentação precisa, declaradas pelas interfaces do
// domínio. As implementações concretas entram em `app/providers.dart` (no
// app) ou nos falsos dos testes, como overrides. Assim a apresentação não
// importa `data` nem `dart:io` (AR-06).

Never _missing(String name) =>
    throw UnimplementedError('$name precisa de um override (app/providers)');

final gameRepositoryProvider = Provider<GameRepository>(
  (ref) => _missing('gameRepositoryProvider'),
);

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => _missing('settingsRepositoryProvider'),
);

final statsRepositoryProvider = Provider<StatsRepository>(
  (ref) => _missing('statsRepositoryProvider'),
);

final dailyRepositoryProvider = Provider<DailyRepository>(
  (ref) => _missing('dailyRepositoryProvider'),
);

final dailyPuzzleSourceProvider = Provider<DailyPuzzleSource>(
  (ref) => _missing('dailyPuzzleSourceProvider'),
);

final puzzleGeneratorProvider = Provider<PuzzleGenerator>(
  (ref) => _missing('puzzleGeneratorProvider'),
);

final techniqueFinderProvider = Provider<TechniqueFinder>(
  (ref) => _missing('techniqueFinderProvider'),
);

/// Relógio do tempo de jogo; os testes usam um que anda sob comando.
final clockProvider = Provider<Clock>((ref) => SystemClock());

/// Que dia é hoje, para o desafio diário.
final todayProvider = Provider<Today>((ref) => const SystemToday());

final feedbackServiceProvider = Provider<FeedbackService>(
  (ref) => const FeedbackService(),
);

/// Cor do papel de parede (Material You), ou `null` se o sistema não informa.
/// Lida ao abrir o app: uma troca de papel de parede vale na próxima abertura.
final wallpaperColorProvider = Provider<Color?>((ref) => null);

/// Configurações lidas antes do primeiro quadro.
final initialSettingsProvider = Provider<Settings>((ref) => Settings.defaults);

/// Partida salva encontrada ao abrir o app.
final initialGameProvider = Provider<GameSession?>((ref) => null);
