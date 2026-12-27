import 'package:sudoku/domain/entities/board.dart';
import 'package:sudoku/domain/entities/board_delta.dart';
import 'package:sudoku/domain/entities/cell.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/entities/hint.dart';
import 'package:sudoku/domain/entities/variant.dart';

/// Formato inválido ou versão desconhecida do arquivo salvo.
final class SaveFormatException implements Exception {
  const new(this.message);

  final String message;

  @override
  String toString() => 'SaveFormatException: $message';
}

/// Converte [GameSession] de e para JSON.
///
/// Formato (versão 2):
///
/// ```json
/// {
///   "schemaVersion": 2,
///   "difficulty": "medium",
///   "technique": "xWing",                 // só no treino
///   "variant": "mini",                    // só fora do clássico
///   "solution": "534678912...",          // 81 dígitos
///   "board": {"v": "53..7....", "g": "11001...", "n": {"2": 5}},
///   "elapsedMs": 252000,
///   "isPaused": true,
///   "mistakes": 1,
///   "hints": 2,                           // opcional (0 se ausente)
///   "hinted": [2, 40],                    // opcional (vazio se ausente)
///   "undo": [[2, 0, 4, 11, 32, 0], ...],
///   "redo": [...]
/// }
/// ```
///
/// Num tabuleiro, `v` traz os valores (`.` = vazio), `g` marca as pistas com
/// `1` e `n` guarda só as células com rascunho (índice → máscara de 9 bits).
///
/// No histórico, cada passo é uma lista de trios `índice, antes, depois`, só
/// com as células que mudaram. Uma célula é `valor + máscara do rascunho × 16`.
///
/// A versão 1 (app 1.0.x) guardava em `undo` e `redo` o tabuleiro inteiro de
/// cada passo; `_migrate` a converte.
abstract final class GameSessionCodec {
  static const int schemaVersion = 2;

  static Map<String, Object?> encode(GameSession s) => {
    'schemaVersion': schemaVersion,
    'difficulty': s.difficulty.name,
    'technique': ?s.technique?.name,
    if (s.variant != Variant.classic) 'variant': s.variant.name,
    'solution': s.solution.join(),
    'board': encodeBoard(s.board),
    'elapsedMs': s.elapsed.inMilliseconds,
    'isPaused': s.isPaused,
    'mistakes': s.mistakes,
    'hints': s.hintsUsed,
    'hinted': [...s.hintedCells],
    'undo': [for (final d in s.undoStack) _encodeDelta(d)],
    'redo': [for (final d in s.redoStack) _encodeDelta(d)],
  };

  /// Lança [SaveFormatException] se o JSON não for uma partida válida.
  static GameSession decode(Object? json) {
    try {
      final map = _migrate(_asMap(json));
      final variant = switch (map['variant']) {
        null => Variant.classic,
        final name => Variant.values.byName(name as String),
      };
      final solution = _digits(map['solution'], variant, allowEmpty: false);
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
        board: decodeBoard(map['board'], variant),
        solution: solution,
        technique: switch (map['technique']) {
          null => null,
          final name => HintTechnique.values.byName(name as String),
        },
        elapsed: Duration(milliseconds: elapsedMs),
        isPaused: map['isPaused']! as bool,
        mistakes: mistakes,
        hintsUsed: (map['hints'] ?? 0) as int,
        hintedCells: {
          ...((map['hinted'] ?? const <int>[]) as List).cast<int>(),
        },
        undoStack: [for (final d in map['undo']! as List) _decodeDelta(d)],
        redoStack: [for (final d in map['redo']! as List) _decodeDelta(d)],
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
    for (var i = 0; i < board.cells.length; i++) {
      final c = board[i];
      values.write(c.isEmpty ? '.' : c.value);
      givens.write(c.isGiven ? '1' : '0');
      if (c.hasNotes) notes['$i'] = c.notes;
    }
    return {'v': values.toString(), 'g': givens.toString(), 'n': notes};
  }

  static Board decodeBoard(Object? json, [Variant variant = Variant.classic]) {
    final map = _asMap(json);
    final values = _digits(map['v'], variant, allowEmpty: true);
    final givens = map['g']! as String;
    if (givens.length != variant.cellCount ||
        givens.split('').any((ch) => ch != '0' && ch != '1')) {
      throw const SaveFormatException('marcas de pista inválidas');
    }
    final notes = _asMap(map['n']);
    return Board([
      for (var i = 0; i < variant.cellCount; i++)
        _cell(values[i], isGiven: givens[i] == '1', notes: notes['$i']),
    ], variant: variant);
  }

  static List<int> _encodeDelta(BoardDelta delta) => [
    for (final c in delta.changes) ...[
      c.index,
      _packCell(c.before),
      _packCell(c.after),
    ],
  ];

  static BoardDelta _decodeDelta(Object? json) {
    final raw = (json! as List).cast<int>();
    if (raw.isEmpty || raw.length % 3 != 0) {
      throw const SaveFormatException('passo do histórico incompleto');
    }
    return BoardDelta([
      for (var k = 0; k < raw.length; k += 3)
        CellChange(raw[k], _unpackCell(raw[k + 1]), _unpackCell(raw[k + 2])),
    ]);
  }

  static int _packCell(Cell c) => c.value | c.notes << 4;

  static Cell _unpackCell(int packed) {
    final value = packed & 0xF;
    if (packed < 0 || value > 9) {
      throw SaveFormatException('célula inválida no histórico: $packed');
    }
    return _cell(value, isGiven: false, notes: packed >> 4);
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

  /// Ponto de migração entre versões do formato. Versões desconhecidas
  /// (inclusive mais novas) são recusadas.
  static Map<String, Object?> _migrate(Map<String, Object?> map) {
    final version = map['schemaVersion'];
    return switch (version) {
      schemaVersion => map,
      1 => _fromV1(map),
      _ => throw SaveFormatException('schemaVersion $version'),
    };
  }

  /// Versão 1 → 2: troca os tabuleiros inteiros do histórico pelas diferenças
  /// entre tabuleiros vizinhos.
  static Map<String, Object?> _fromV1(Map<String, Object?> map) {
    final current = decodeBoard(map['board']);
    // Nas duas pilhas, o último tabuleiro é o vizinho do atual.
    List<Object?> convert(Object? stack, {required bool forward}) {
      final boards = [for (final b in stack! as List) decodeBoard(b), current];
      return [
        for (var k = 0; k < boards.length - 1; k++)
          if (boards[k] != boards[k + 1])
            _encodeDelta(
              forward
                  ? _sameGivens(boards[k + 1], boards[k])
                  : _sameGivens(boards[k], boards[k + 1]),
            ),
      ];
    }

    return {
      ...map,
      'schemaVersion': schemaVersion,
      'undo': convert(map['undo'], forward: false),
      'redo': convert(map['redo'], forward: true),
    };
  }

  static BoardDelta _sameGivens(Board from, Board to) {
    final delta = BoardDelta.between(from, to);
    if (delta.changes.any((c) => c.before.isGiven || c.after.isGiven)) {
      throw const SaveFormatException('histórico com pistas diferentes');
    }
    return delta;
  }

  static Map<String, Object?> _asMap(Object? json) {
    if (json is! Map) throw const SaveFormatException('objeto esperado');
    return json.cast<String, Object?>();
  }

  static List<int> _digits(
    Object? raw,
    Variant variant, {
    required bool allowEmpty,
  }) {
    if (raw is! String || raw.length != variant.cellCount) {
      throw SaveFormatException(
        'tabuleiro precisa ter ${variant.cellCount} posições',
      );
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
