import 'package:sudoku/data/codecs/game_session_codec.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/duel.dart';
import 'package:sudoku/domain/entities/duel_code.dart';
import 'package:sudoku/domain/services/duel_codec.dart';

/// Converte [DuelBook] de e para JSON.
///
/// ```json
/// {
///   "schemaVersion": 1,
///   "duels": [{
///     "id": "3a9107c45e22b86d", "role": "host", "level": "hard",
///     "givens": "81 dígitos", "state": "playing",
///     "start": {"bootMs": 86400000, "bootCount": 41,
///               "seenMs": 61000, "seenWallMs": 1798372861000},
///     "mine": null, "theirs": {"seconds": 754, "mistakes": 2},
///     "previous": null, "score": [1, 0]
///   }],
///   "used": ["3a9107c45e22b86d"],
///   "restarted": true                    // opcional (false se ausente)
/// }
/// ```
///
/// `start` só existe com o duelo em andamento. As marcas `gaveUp`,
/// `approximate`, `counted`, `hidden` e `unseen` só aparecem quando valem.
abstract final class DuelsCodec {
  static const int schemaVersion = 1;

  static final _id = RegExp(r'^[0-9a-f]{16}$');

  static Map<String, Object?> encode(DuelBook book) => {
    'schemaVersion': schemaVersion,
    'duels': [for (final duel in book.duels) _encodeDuel(duel)],
    'used': [...book.used],
    if (book.restarted) 'restarted': true,
  };

  static Map<String, Object?> _encodeDuel(Duel d) => {
    'id': d.id,
    'role': d.role.name,
    'level': d.level.name,
    'givens': d.givens.join(),
    'state': d.state.name,
    'start': switch (d.timer) {
      null => null,
      final t => {
        'bootMs': t.startBoot.inMilliseconds,
        'bootCount': t.bootCount,
        'seenMs': t.seen.inMilliseconds,
        'seenWallMs': t.seenWall.millisecondsSinceEpoch,
        if (t.approximate) 'approximate': true,
      },
    },
    'mine': _encodeResult(d.mine),
    'theirs': _encodeResult(d.theirs),
    'previous': d.previous,
    'score': [d.score.mine, d.score.theirs],
    if (d.counted) 'counted': true,
    if (d.hidden) 'hidden': true,
    if (d.unseen) 'unseen': true,
  };

  static Map<String, Object?>? _encodeResult(DuelResult? r) => r == null
      ? null
      : {
          'seconds': r.time.inSeconds,
          'mistakes': r.mistakes,
          if (r.gaveUp) 'gaveUp': true,
          if (r.approximate) 'approximate': true,
        };

  /// Lança [SaveFormatException] se o JSON não for válido, for incoerente ou
  /// for de uma versão mais nova.
  static DuelBook decode(Object? json) {
    try {
      final map = (json! as Map).cast<String, Object?>();
      if (map['schemaVersion'] != schemaVersion) {
        throw SaveFormatException('schemaVersion ${map['schemaVersion']}');
      }
      final book = DuelBook(
        duels: [for (final d in map['duels']! as List) _decodeDuel(d)],
        used: {...(map['used']! as List).cast<String>()},
        restarted: (map['restarted'] ?? false) as bool,
      );
      final ids = {for (final d in book.duels) d.id};
      final playing = book.duels.where((d) => d.state == DuelState.playing);
      if (ids.length != book.duels.length || playing.length > 1) {
        throw const SaveFormatException('duelos repetidos');
      }
      return book;
    } on SaveFormatException {
      rethrow;
    } on Object catch (e) {
      // TypeError, ArgumentError…
      throw SaveFormatException('$e');
    }
  }

  static Duel _decodeDuel(Object? json) {
    final map = (json! as Map).cast<String, Object?>();
    final givens = map['givens']! as String;
    final score = (map['score']! as List).cast<int>();
    final duel = Duel(
      id: map['id']! as String,
      role: DuelRole.values.byName(map['role']! as String),
      level: Difficulty.values.byName(map['level']! as String),
      givens: [for (final ch in givens.split('')) int.parse(ch)],
      timer: switch (map['start']) {
        null => null,
        final start => _decodeTimer(start),
      },
      mine: _decodeResult(map['mine']),
      theirs: _decodeResult(map['theirs']),
      previous: map['previous'] as String?,
      score: (mine: score[0], theirs: score[1]),
      counted: _mark(map, 'counted'),
      hidden: _mark(map, 'hidden'),
      unseen: _mark(map, 'unseen'),
    );
    final coherent =
        _id.hasMatch(duel.id) &&
        DuelCodec.looksPlayable(duel.givens) &&
        duel.state.name == map['state'] &&
        (duel.mine == null || duel.timer == null);
    if (!coherent) throw SaveFormatException('duelo incoerente: ${duel.id}');
    return duel;
  }

  static DuelTimer _decodeTimer(Object json) {
    final map = (json as Map).cast<String, Object?>();
    return DuelTimer(
      startBoot: Duration(milliseconds: map['bootMs']! as int),
      bootCount: map['bootCount']! as int,
      seen: Duration(milliseconds: map['seenMs']! as int),
      seenWall: DateTime.fromMillisecondsSinceEpoch(map['seenWallMs']! as int),
      approximate: _mark(map, 'approximate'),
    );
  }

  static DuelResult? _decodeResult(Object? json) {
    if (json == null) return null;
    final map = (json as Map).cast<String, Object?>();
    return DuelResult(
      time: Duration(seconds: map['seconds']! as int),
      mistakes: map['mistakes']! as int,
      gaveUp: _mark(map, 'gaveUp'),
      approximate: _mark(map, 'approximate'),
    );
  }

  static bool _mark(Map<String, Object?> map, String name) =>
      (map[name] ?? false) as bool;
}
