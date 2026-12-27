import 'dart:typed_data';

import 'package:sudoku/domain/entities/board.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/duel_code.dart';
import 'package:sudoku/domain/entities/variant.dart';

/// Por que um texto não virou um código de duelo.
enum DuelCodeError {
  /// Não há código, ou ele está cortado ou alterado.
  notFound,

  /// O código está inteiro, mas é de um formato que este app não conhece.
  newer,

  /// O código está inteiro, mas o tabuleiro não serve.
  badPuzzle,
}

final class DuelCodeException implements Exception {
  const new(this.error);

  final DuelCodeError error;

  @override
  String toString() => 'DuelCodeException: ${error.name}';
}

/// Converte convites, resultados e revanches em texto e de volta.
///
/// Um código é [prefix] seguido de Base32, sem os símbolos que os apps de
/// mensagem usam como formatação. Os campos, em ordem:
///
/// | Campo | Bytes | Convite | Resultado | Revanche |
/// |---|---|---|---|---|
/// | versão e tipo, 4 bits cada | 1 | sim | sim | sim |
/// | nível | 1 | sim | | sim |
/// | identificador | 8 | sim | sim | sim |
/// | pistas, 81 dígitos como um número só | 34 | sim | | sim |
/// | identificador do duelo anterior | 8 | | | sim |
/// | tempo em segundos | 3 | | sim | sim |
/// | erros | 1 | | sim | sim |
/// | marcas; na revanche, também "já começou" | 1 | | sim | sim |
/// | CRC-32 dos anteriores | 4 | sim | sim | sim |
///
/// O texto que chega não é confiável: [decode] limita o tamanho antes de
/// qualquer outra coisa e só lança [DuelCodeException]. Se o tabuleiro tem
/// solução única é outra conferência, mais cara (`PuzzleChecker`).
abstract final class DuelCodec {
  static const prefix = 'SUDOKU:';

  /// Um texto maior que isto é recusado sem ser lido.
  static const maxTextLength = 2000;

  /// Um código maior que isto, com o prefixo, é recusado sem ser decodificado.
  static const maxCodeLength = 200;

  static const minClues = 17;
  static const maxClues = 80;

  /// Os erros viajam num byte: acima disto, vai o máximo.
  static const maxMistakes = 255;

  /// Prazo de um duelo; nenhum resultado passa dele.
  static const maxTime = Duration(hours: 24);

  static const _version = 1;
  static const _invite = 1;
  static const _report = 2;
  static const _rematch = 3;

  static const _fromHost = 1;
  static const _gaveUp = 2;
  static const _approximate = 4;
  static const _started = 8;

  static const _puzzleBytes = 34;
  static const _crcBytes = 4;
  static const _alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';

  static final _pattern = RegExp('$prefix([A-Z2-7]+)');
  static final BigInt _puzzleLimit = BigInt.from(10)
      .pow(Variant.classic.cellCount);

  static String encode(DuelCode code) {
    final bytes = BytesBuilder();
    switch (code) {
      case DuelInvite(:final id, :final level, :final givens):
        final previous = code is DuelRematch ? code.previous : null;
        bytes
          ..addByte(_version << 4 | (previous == null ? _invite : _rematch))
          ..addByte(level.index)
          ..add(_idBytes(id))
          ..add(_puzzleToBytes(givens));
        if (code is DuelRematch) {
          _addReport(bytes, code.previous, started: code.started);
        }
      case DuelReport():
        bytes.addByte(_version << 4 | _report);
        _addReport(bytes, code);
    }
    final crc = _crc32(bytes.toBytes());
    for (var shift = 24; shift >= 0; shift -= 8) {
      bytes.addByte(crc >> shift & 0xFF);
    }
    return prefix + _toBase32(bytes.takeBytes());
  }

  /// Acha o código em [text], que pode ser a mensagem inteira, e o lê. Com
  /// mais de um, vale o primeiro que servir.
  ///
  /// Lança [DuelCodeException] se nenhum servir.
  static DuelCode decode(String text) {
    if (text.length > maxTextLength) {
      throw const DuelCodeException(DuelCodeError.notFound);
    }
    var error = DuelCodeError.notFound;
    for (final match in _pattern.allMatches(text.toUpperCase())) {
      if (match[0]!.length > maxCodeLength) continue;
      try {
        return _parse(_fromBase32(match[1]!));
      } on DuelCodeException catch (e) {
        // Um motivo específico ajuda mais que "não encontrei".
        if (error == DuelCodeError.notFound) error = e.error;
      }
    }
    throw DuelCodeException(error);
  }

  static DuelCode _parse(Uint8List all) {
    final reader = _Reader(all);
    if (all.length <= _crcBytes) reader.fail();
    final body = Uint8List.sublistView(all, 0, all.length - _crcBytes);
    final crc = ByteData.sublistView(all, body.length).getUint32(0);
    if (_crc32(body) != crc) reader.fail();
    final head = reader.byte();
    // Daqui em diante o código está inteiro. Um tipo desconhecido também só
    // pode vir de um app mais novo.
    if (head >> 4 == 0) reader.fail();
    if (head >> 4 > _version || (head & 0xF) > _rematch) {
      reader.fail(DuelCodeError.newer);
    }
    final code = switch (head & 0xF) {
      _invite => _readInvite(reader),
      _report => _readReport(reader),
      _rematch => _readInvite(reader, rematch: true),
      _ => reader.fail(),
    };
    if (reader.left != _crcBytes) reader.fail();
    return code;
  }

  static DuelInvite _readInvite(_Reader reader, {bool rematch = false}) {
    final level = reader.byte();
    if (level >= Difficulty.values.length) reader.fail();
    final id = _idOf(reader.bytes(8));
    final puzzle = reader.bytes(_puzzleBytes);
    // Os campos vêm inteiros antes de o tabuleiro ser julgado.
    final (previous, :started) = rematch
        ? _readMarkedReport(reader)
        : (null, started: false);
    if (reader.left != _crcBytes) reader.fail();
    final givens = _puzzleFromBytes(puzzle);
    if (givens == null) reader.fail(DuelCodeError.badPuzzle);
    return previous == null
        ? DuelInvite(id, level: Difficulty.values[level], givens: givens)
        : DuelRematch(
            id,
            level: Difficulty.values[level],
            givens: givens,
            previous: previous,
            started: started,
          );
  }

  static void _addReport(
    BytesBuilder bytes,
    DuelReport report, {
    bool started = false,
  }) {
    final DuelReport(:result) = report;
    final seconds = result.time.inSeconds.clamp(0, maxTime.inSeconds);
    bytes
      ..add(_idBytes(report.id))
      ..add([seconds >> 16, seconds >> 8 & 0xFF, seconds & 0xFF])
      ..addByte(result.mistakes.clamp(0, maxMistakes))
      ..addByte(
        (report.fromHost ? _fromHost : 0) |
            (result.gaveUp ? _gaveUp : 0) |
            (result.approximate ? _approximate : 0) |
            (started ? _started : 0),
      );
  }

  static DuelReport _readReport(_Reader reader) {
    final (report, :started) = _readMarkedReport(reader);
    if (started) reader.fail();
    return report;
  }

  static (DuelReport, {bool started}) _readMarkedReport(_Reader reader) {
    final id = _idOf(reader.bytes(8));
    final time = reader.bytes(3);
    final seconds = time[0] << 16 | time[1] << 8 | time[2];
    final mistakes = reader.byte();
    final marks = reader.byte();
    if (seconds > maxTime.inSeconds) reader.fail();
    if (marks > (_fromHost | _gaveUp | _approximate | _started)) reader.fail();
    final report = DuelReport(
      id,
      fromHost: marks & _fromHost != 0,
      result: DuelResult(
        time: Duration(seconds: seconds),
        mistakes: mistakes,
        gaveUp: marks & _gaveUp != 0,
        approximate: marks & _approximate != 0,
      ),
    );
    return (report, started: marks & _started != 0);
  }

  /// Indica se [givens] pode ser um tabuleiro: 81 casas, de [minClues] a
  /// [maxClues] pistas e nenhuma repetida em linha, coluna ou bloco.
  static bool looksPlayable(List<int> givens) {
    if (givens.length != Variant.classic.cellCount) return false;
    if (givens.any((v) => v < 0 || v > 9)) return false;
    final clues = givens.where((v) => v != 0).length;
    return clues >= minClues &&
        clues <= maxClues &&
        Board.fromGivens(givens).conflicts.isEmpty;
  }

  static List<int> _idBytes(String id) => [
    for (var i = 0; i < 16; i += 2)
      int.parse(id.substring(i, i + 2), radix: 16),
  ];

  static String _idOf(Uint8List bytes) =>
      [for (final b in bytes) b.toRadixString(16).padLeft(2, '0')].join();

  static Uint8List _puzzleToBytes(List<int> givens) {
    var number = BigInt.parse(givens.join());
    final bytes = Uint8List(_puzzleBytes);
    for (var i = _puzzleBytes - 1; i >= 0; i--) {
      bytes[i] = (number & BigInt.from(0xFF)).toInt();
      number >>= 8;
    }
    return bytes;
  }

  static List<int>? _puzzleFromBytes(Uint8List bytes) {
    var number = BigInt.zero;
    for (final b in bytes) {
      number = number << 8 | BigInt.from(b);
    }
    if (number >= _puzzleLimit) return null;
    final digits = number.toString().padLeft(Variant.classic.cellCount, '0');
    final givens = [for (final ch in digits.split('')) int.parse(ch)];
    return looksPlayable(givens) ? givens : null;
  }

  static String _toBase32(Uint8List bytes) {
    final out = StringBuffer();
    var buffer = 0;
    var bits = 0;
    for (final b in bytes) {
      buffer = buffer << 8 | b;
      bits += 8;
      while (bits >= 5) {
        bits -= 5;
        out.write(_alphabet[buffer >> bits & 31]);
      }
      buffer &= (1 << bits) - 1;
    }
    if (bits > 0) out.write(_alphabet[buffer << (5 - bits) & 31]);
    return out.toString();
  }

  static Uint8List _fromBase32(String text) {
    final out = BytesBuilder();
    var buffer = 0;
    var bits = 0;
    for (var i = 0; i < text.length; i++) {
      buffer = buffer << 5 | _alphabet.indexOf(text[i]);
      bits += 5;
      if (bits >= 8) {
        bits -= 8;
        out.addByte(buffer >> bits & 0xFF);
        buffer &= (1 << bits) - 1;
      }
    }
    // O que sobra é só enchimento: menos de uma letra, e tudo zero.
    if (bits >= 5 || buffer != 0) {
      throw const DuelCodeException(DuelCodeError.notFound);
    }
    return out.takeBytes();
  }

  /// CRC-32 comum (o do ZIP e do PNG).
  static int _crc32(List<int> bytes) {
    var crc = 0xFFFFFFFF;
    for (final b in bytes) {
      crc ^= b;
      for (var i = 0; i < 8; i++) {
        crc = crc & 1 == 1 ? crc >> 1 ^ 0xEDB88320 : crc >> 1;
      }
    }
    return crc ^ 0xFFFFFFFF;
  }
}

/// Lê bytes em ordem e recusa o código se eles acabarem antes da hora.
final class _Reader {
  new(this._bytes);

  final Uint8List _bytes;
  var _position = 0;

  int get left => _bytes.length - _position;

  int byte() => bytes(1)[0];

  Uint8List bytes(int count) {
    if (left < count) fail();
    return Uint8List.sublistView(_bytes, _position, _position += count);
  }

  Never fail([DuelCodeError error = DuelCodeError.notFound]) =>
      throw DuelCodeException(error);
}
