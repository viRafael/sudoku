import 'dart:convert';
import 'dart:io';

import 'package:sudoku/data/codecs/daily_codec.dart';
import 'package:sudoku/data/repositories/file_game_repository.dart';
import 'package:sudoku/data/repositories/json_file_store.dart';
import 'package:sudoku/domain/core/result.dart';
import 'package:sudoku/domain/entities/daily_progress.dart';
import 'package:sudoku/domain/entities/daily_puzzle.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/repositories/daily_repository.dart';
import 'package:sudoku/domain/repositories/game_repository.dart';

/// Guarda os dias concluídos em [fileName] e cada partida em andamento em
/// `daily/2026-12-27-hard.json`, no mesmo formato da partida normal.
class FileDailyRepository implements DailyRepository {
  new(Directory directory)
    : _games = Directory('${directory.path}/daily'),
      _progress = JsonFileStore(
        directory,
        fileName,
        encode: (p) async => jsonEncode(DailyCodec.encode(p)),
        decode: (text) => DailyCodec.decode(jsonDecode(text)),
        whenUnreadable: () => DailyProgress(const {}, true),
      );

  static const fileName = 'daily.json';

  final Directory _games;
  final JsonFileStore<DailyProgress> _progress;
  final Map<DailyPuzzle, GameRepository> _open = {};

  static String _nameOf(DailyPuzzle p) => '$p.json';

  @override
  Future<Result<DailyProgress>> load() async =>
      switch (await _progress.load()) {
        Ok(:final value) => Ok(value ?? DailyProgress()),
        Err(:final error, :final stackTrace) => Err(error, stackTrace),
      };

  @override
  Future<Result<void>> complete(
    DailyPuzzle puzzle, {
    required Future<void> after,
  }) => _progress.update((current) async {
    await after;
    return (current ?? DailyProgress()).complete(puzzle);
  });

  @override
  Future<Result<void>> acknowledgeRestart() => _progress.update(
    (current) => (current ?? DailyProgress()).acknowledged(),
  );

  @override
  Future<Set<Difficulty>> savedOn(DailyDate date) async => {
    for (final level in Difficulty.values)
      if (File('${_games.path}/${_nameOf(DailyPuzzle(date, level))}')
          .existsSync())
        level,
  };

  @override
  GameRepository gameOf(DailyPuzzle puzzle) => _open.putIfAbsent(
    puzzle,
    () => FileGameRepository(_games, name: _nameOf(puzzle)),
  );
}
