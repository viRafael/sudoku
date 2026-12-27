import 'dart:io';

import 'package:sudoku/data/repositories/file_game_repository.dart';
import 'package:sudoku/data/repositories/file_stats_repository.dart';
import 'package:sudoku/domain/entities/game_mode.dart';
import 'package:sudoku/domain/repositories/game_repository.dart';
import 'package:sudoku/domain/repositories/mode_repository.dart';
import 'package:sudoku/domain/repositories/stats_repository.dart';

/// Guarda a partida de cada modo em `modes/<modo>.json` e as estatísticas em
/// `modes/<modo>-stats.json`.
class FileModeRepository implements ModeRepository {
  new(Directory directory) : _games = Directory('${directory.path}/modes');

  final Directory _games;
  final Map<GameMode, GameRepository> _open = {};
  final Map<GameMode, StatsRepository> _stats = {};

  @override
  GameRepository gameOf(GameMode mode) => _open.putIfAbsent(
    mode,
    () => FileGameRepository(_games, name: '${mode.name}.json'),
  );

  @override
  StatsRepository? statsOf(GameMode mode) => mode == GameMode.training
      ? null
      : _stats.putIfAbsent(
          mode,
          () => FileStatsRepository(_games, name: '${mode.name}-stats.json'),
        );
}
