import 'dart:io';

import 'package:sudoku/data/repositories/file_game_repository.dart';
import 'package:sudoku/domain/entities/game_mode.dart';
import 'package:sudoku/domain/repositories/game_repository.dart';
import 'package:sudoku/domain/repositories/mode_repository.dart';
import 'package:sudoku/domain/repositories/stats_repository.dart';

/// Guarda a partida de cada modo em `modes/<modo>.json`.
class FileModeRepository implements ModeRepository {
  new(Directory directory) : _games = Directory('${directory.path}/modes');

  final Directory _games;
  final Map<GameMode, GameRepository> _open = {};

  @override
  GameRepository gameOf(GameMode mode) => _open.putIfAbsent(
    mode,
    () => FileGameRepository(_games, name: '${mode.name}.json'),
  );

  @override
  StatsRepository? statsOf(GameMode mode) => switch (mode) {
    GameMode.training => null,
  };
}
