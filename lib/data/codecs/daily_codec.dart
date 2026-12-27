import 'package:sudoku/data/codecs/game_session_codec.dart';
import 'package:sudoku/domain/entities/daily_progress.dart';
import 'package:sudoku/domain/entities/daily_puzzle.dart';
import 'package:sudoku/domain/entities/difficulty.dart';

/// Converte [DailyProgress] de e para JSON.
///
/// ```json
/// {"schemaVersion": 1, "days": {"2026-12-27": 5}, "restarted": true}
/// ```
///
/// `restarted` é opcional: `false` se ausente.
///
/// Cada nível é um bit: Fácil 1, Médio 2, Difícil 4, Especialista 8.
abstract final class DailyCodec {
  static const int schemaVersion = 1;

  static int _bit(Difficulty d) => switch (d) {
    Difficulty.easy => 1,
    Difficulty.medium => 2,
    Difficulty.hard => 4,
    Difficulty.expert => 8,
  };

  static Map<String, Object?> encode(DailyProgress progress) => {
    'schemaVersion': schemaVersion,
    'days': {
      for (final date in progress.days.keys.toList()..sort())
        '$date': progress.on(date).fold(0, (bits, d) => bits | _bit(d)),
    },
    if (progress.restarted) 'restarted': true,
  };

  /// Lança [SaveFormatException] se o JSON não for válido ou for de uma versão
  /// mais nova.
  static DailyProgress decode(Object? json) {
    try {
      final map = (json! as Map).cast<String, Object?>();
      if (map['schemaVersion'] != schemaVersion) {
        throw SaveFormatException('schemaVersion ${map['schemaVersion']}');
      }
      return DailyProgress({
        for (final MapEntry(:key, :value) in (map['days']! as Map).entries)
          _date(key as String): _levels(value as int),
      }, (map['restarted'] ?? false) as bool);
    } on SaveFormatException {
      rethrow;
    } on Object catch (e) {
      // TypeError…
      throw SaveFormatException('$e');
    }
  }

  static DailyDate _date(String text) =>
      DailyDate.tryParse(text) ?? (throw SaveFormatException('data $text'));

  static Set<Difficulty> _levels(int bits) {
    if (bits < 1 || bits > 15) throw SaveFormatException('níveis $bits');
    return {
      for (final d in Difficulty.values)
        if (bits & _bit(d) != 0) d,
    };
  }
}
