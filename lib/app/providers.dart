import 'dart:ui' show Color;

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:sudoku/data/services/engine_daily_source.dart';
import 'package:sudoku/data/services/engine_mode_puzzles.dart';
import 'package:sudoku/data/services/engine_puzzle_checker.dart';
import 'package:sudoku/data/services/engine_puzzle_generator.dart';
import 'package:sudoku/data/services/engine_technique_finder.dart';
import 'package:sudoku/data/services/system_channel.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/entities/settings.dart';
import 'package:sudoku/domain/repositories/daily_repository.dart';
import 'package:sudoku/domain/repositories/duel_repository.dart';
import 'package:sudoku/domain/repositories/game_repository.dart';
import 'package:sudoku/domain/repositories/mode_repository.dart';
import 'package:sudoku/domain/repositories/settings_repository.dart';
import 'package:sudoku/domain/repositories/stats_repository.dart';
import 'package:sudoku/presentation/di.dart';

/// Liga as interfaces de `presentation/di.dart` às implementações de `data`.
/// Só o `main` usa; os testes trocam por falsos.
///
/// Recebe os repositórios já criados: o `main` usa as mesmas instâncias para
/// a leitura inicial, então há um só repositório da partida (e uma só fila de
/// gravação, D76).
List<Override> appOverrides({
  required GameRepository games,
  required SettingsRepository settingsRepository,
  required StatsRepository stats,
  required DailyRepository daily,
  required DuelRepository duels,
  required ModeRepository modes,
  required Settings settings,
  required GameSession? saved,
  Color? wallpaperColor,
}) => [
  gameRepositoryProvider.overrideWithValue(games),
  settingsRepositoryProvider.overrideWithValue(settingsRepository),
  statsRepositoryProvider.overrideWithValue(stats),
  dailyRepositoryProvider.overrideWithValue(daily),
  dailyPuzzleSourceProvider.overrideWithValue(const EngineDailySource()),
  duelRepositoryProvider.overrideWithValue(duels),
  modeRepositoryProvider.overrideWithValue(modes),
  modePuzzlesProvider.overrideWithValue(const EngineModePuzzles()),
  puzzleCheckerProvider.overrideWithValue(const EnginePuzzleChecker()),
  bootClockProvider.overrideWithValue(const SystemChannel()),
  qrScannerProvider.overrideWithValue(const SystemChannel()),
  textSharerProvider.overrideWithValue(const SystemChannel()),
  puzzleGeneratorProvider.overrideWithValue(const EnginePuzzleGenerator()),
  techniqueFinderProvider.overrideWithValue(const EngineTechniqueFinder()),
  wallpaperColorProvider.overrideWithValue(wallpaperColor),
  initialSettingsProvider.overrideWithValue(settings),
  initialGameProvider.overrideWithValue(saved),
];
