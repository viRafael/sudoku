import 'dart:convert';
import 'dart:io';

import 'package:sudoku/data/codecs/stats_codec.dart';
import 'package:sudoku/data/repositories/json_file_store.dart';
import 'package:sudoku/domain/core/result.dart';
import 'package:sudoku/domain/entities/game_stats.dart';
import 'package:sudoku/domain/repositories/stats_repository.dart';

/// Guarda as estatísticas em [fileName], ou no arquivo de um modo. Fica longe
/// do arquivo da partida: um problema aqui não afeta o jogo.
///
/// Um arquivo ilegível é guardado à parte, e a contagem recomeça marcada com
/// [GameStats.restarted], para a tela avisar.
class FileStatsRepository implements StatsRepository {
  new(Directory directory, {String name = fileName})
    : _store = JsonFileStore(
        directory,
        name,
        encode: (stats) async => jsonEncode(StatsCodec.encode(stats)),
        decode: (text) => StatsCodec.decode(jsonDecode(text)),
        whenUnreadable: () => GameStats(restarted: true),
      );

  static const fileName = 'stats.json';

  final JsonFileStore<GameStats> _store;

  @override
  Future<Result<GameStats>> load() async => switch (await _store.load()) {
    Ok(:final value) => Ok(value ?? GameStats()),
    Err(:final error, :final stackTrace) => Err(error, stackTrace),
  };

  @override
  Future<Result<void>> update(GameStats Function(GameStats current) change) =>
      _store.update((current) => change(current ?? GameStats()));
}
