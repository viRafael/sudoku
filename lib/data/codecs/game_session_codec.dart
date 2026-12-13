import 'package:sudoku/domain/entities/board.dart';
import 'package:sudoku/domain/entities/cell.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/game_session.dart';

/// Formato inválido ou versão desconhecida do arquivo salvo.
final class SaveFormatException implements Exception {
  const new(this.message);

  final String message;

  @override
  String toString() => 'SaveFormatException: $message';
}

/// Converte [GameSession] de e para JSON.
///
/// Formato (versão 1):
///
/// ```json
/// {
///   "schemaVersion": 1,
///   "difficulty": "medium",
///   "solution": "534678912...",          // 81 dígitos
///   "board": {"v": "53..7....", "g": "11001...", "n": {"2": 5}},
///   "elapsedMs": 252000,
///   "isPaused": true,
///   "mistakes": 1,
///   "hints": 2,                           // opcional (0 se ausente)
///   "undo": [<board>, ...],
///   "redo": [<board>, ...]
/// }
/// ```
///
/// Num tabuleiro, `v` traz os valores (`.` = vazio), `g` marca as pistas com
/// `1` e `n` guarda só as células com rascunho (índice → máscara de 9 bits).
abstract final class GameSessionCodec {
  static const int schemaVersion = 1;

  static Map<String, Object?> encode(GameSession s) => {
    'schemaVersion': schemaVersion,
    'difficulty': s.difficulty.name,
    'solution': s.solution.join(),
    'board': encodeBoard(s.board),
    'elapsedMs': s.elapsed.inMilliseconds,
    'isPaused': s.isPaused,
    'mistakes': s.mistakes,
    'hints': s.hintsUsed,
    'undo': [for (final b in s.undoStack) encodeBoard(b)],
    'redo': [for (final b in s.redoStack) encodeBoard(b)],
  };

  /// Lança [SaveFormatException] se o JSON não for uma partida válida.
  static GameSession decode(Object? json) {
    try {
      final map = _migrate(_asMap(json));
      final solution = _digits(map['solution'], allowEmpty: false);
      final difficultyName = map['difficulty']! as String;
      final difficulty = Difficulty.values.firstWhere(
        (d) => d.name == difficultyName,
        orElse: () => throw SaveFormatException('nível $difficultyName'),
      );
      final mistakes = map['mistakes']! as int;
      final elapsedMs = map['elapsedMs']! as int;
      if (mistakes < 0 || elapsedMs < 0) {
        throw const SaveFormatException('valores negativos');
      }
      final session = GameSession(
        difficulty: difficulty,
        board: decodeBoard(map['board']),
        solution: solution,
        elapsed: Duration(milliseconds: elapsedMs),
        isPaused: map['isPaused']! as bool,
        mistakes: mistakes,
        hintsUsed: (map['hints'] ?? 0) as int,
        undoStack: [for (final b in map['undo']! as List) decodeBoard(b)],
        redoStack: [for (final b in map['redo']! as List) decodeBoard(b)],
      );
      // Um arquivo adulterado ou gravado por um bug não pode criar uma
      // partida impossível de concluir.
      final violation = session.invariantViolation();
      if (violation != null) throw SaveFormatException(violation);
      return session;
    } on SaveFormatException {
      rethrow;
    } on Object catch (e) {
      // TypeError, ArgumentError, RangeError, AssertionError…
      throw SaveFormatException('$e');
    }
  }

  static Map<String, Object?> encodeBoard(Board board) {
    final values = StringBuffer();
    final givens = StringBuffer();
    final notes = <String, int>{};
    for (var i = 0; i < Board.cellCount; i++) {
      final c = board[i];
      values.write(c.isEmpty ? '.' : c.value);
      givens.write(c.isGiven ? '1' : '0');
      if (c.hasNotes) notes['$i'] = c.notes;
    }
    return {'v': values.toString(), 'g': givens.toString(), 'n': notes};
  }

  static Board decodeBoard(Object? json) {
    final map = _asMap(json);
    final values = _digits(map['v'], allowEmpty: true);
    final givens = map['g']! as String;
    if (givens.length != Board.cellCount ||
        givens.split('').any((ch) => ch != '0' && ch != '1')) {
      throw const SaveFormatException('marcas de pista inválidas');
    }
    final notes = _asMap(map['n']);
    return Board([
      for (var i = 0; i < Board.cellCount; i++)
        _cell(values[i], isGiven: givens[i] == '1', notes: notes['$i']),
    ]);
  }

  // Validação explícita: os asserts de Cell não rodam no build de release.
  static Cell _cell(int value, {required bool isGiven, Object? notes}) {
    final mask = notes ?? 0;
    if (mask is! int || mask < 0 || mask > 0x1FF) {
      throw SaveFormatException('rascunho inválido: $mask');
    }
    if (isGiven && value == 0) {
      throw const SaveFormatException('pista sem valor');
    }
    return Cell(value: value, isGiven: isGiven, notes: mask);
  }

  /// Ponto de migração entre versões do formato. Hoje só existe a versão 1;
  /// versões desconhecidas (inclusive mais novas) são recusadas.
  static Map<String, Object?> _migrate(Map<String, Object?> map) {
    final version = map['schemaVersion'];
    return switch (version) {
      schemaVersion => map,
      _ => throw SaveFormatException('schemaVersion $version'),
    };
  }

  static Map<String, Object?> _asMap(Object? json) {
    if (json is! Map) throw const SaveFormatException('objeto esperado');
    return json.cast<String, Object?>();
  }

  static List<int> _digits(Object? raw, {required bool allowEmpty}) {
    if (raw is! String || raw.length != Board.cellCount) {
      throw const SaveFormatException('tabuleiro precisa ter 81 posições');
    }
    return [
      for (final ch in raw.split(''))
        if (ch == '.' && allowEmpty)
          0
        else if ('123456789'.contains(ch))
          int.parse(ch)
        else
          throw SaveFormatException('caractere "$ch"'),
    ];
  }
}
