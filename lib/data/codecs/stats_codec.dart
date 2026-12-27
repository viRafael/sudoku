import 'package:sudoku/data/codecs/game_session_codec.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/game_stats.dart';

/// Converte [GameStats] de e para JSON.
///
/// ```json
/// {
///   "schemaVersion": 1,
///   "levels": {
///     "hard": {"done": 12, "timed": 9, "sumMs": 8100000, "bestMs": 612000}
///   },
///   "recent": ["530070000600195000..."],  // pistas, 81 dígitos cada
///   "restarted": true                      // opcional (false se ausente)
/// }
/// ```
///
/// Só entram os níveis já concluídos. `bestMs` falta quando `timed` é 0.
abstract final class StatsCodec {
  static const int schemaVersion = 1;

  static Map<String, Object?> encode(GameStats stats) => {
    'schemaVersion': schemaVersion,
    'levels': {
      for (final d in Difficulty.values)
        if (stats[d] case final s when s.completed > 0)
          d.name: {
            'done': s.completed,
            'timed': s.timed,
            'sumMs': s.total.inMilliseconds,
            'bestMs': ?s.best?.inMilliseconds,
          },
    },
    'recent': stats.recent,
    if (stats.restarted) 'restarted': true,
  };

  /// Lança [SaveFormatException] se o JSON não for válido ou for de uma versão
  /// mais nova.
  static GameStats decode(Object? json) {
    try {
      final map = (json! as Map).cast<String, Object?>();
      if (map['schemaVersion'] != schemaVersion) {
        throw SaveFormatException('schemaVersion ${map['schemaVersion']}');
      }
      final levels = (map['levels']! as Map).cast<String, Object?>();
      return GameStats(
        levels: {
          for (final MapEntry(:key, :value) in levels.entries)
            Difficulty.values.byName(key): _level(value),
        },
        recent: (map['recent']! as List).cast<String>(),
        restarted: (map['restarted'] ?? false) as bool,
      );
    } on SaveFormatException {
      rethrow;
    } on Object catch (e) {
      // TypeError, ArgumentError…
      throw SaveFormatException('$e');
    }
  }

  static LevelStats _level(Object? json) {
    final map = (json! as Map).cast<String, Object?>();
    final done = map['done']! as int;
    final timed = map['timed']! as int;
    final sum = map['sumMs']! as int;
    final best = map['bestMs'] as int?;
    final coherent =
        timed >= 0 &&
        done >= timed &&
        (timed == 0
            ? sum == 0 && best == null
            : best != null && best >= 0 && best * timed <= sum);
    if (!coherent) throw SaveFormatException('totais incoerentes: $map');
    return LevelStats(
      completed: done,
      timed: timed,
      total: Duration(milliseconds: sum),
      best: best == null ? null : Duration(milliseconds: best),
    );
  }
}
