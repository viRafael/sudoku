import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku/data/codecs/game_session_codec.dart';
import 'package:sudoku/domain/usecases/pause_game.dart';
import 'package:sudoku/domain/usecases/place_number.dart';
import 'package:sudoku/domain/usecases/toggle_note.dart';
import 'package:sudoku/domain/usecases/undo_move.dart';

import '../support/fakes.dart';

void main() {
  final played = () {
    var s = newSession();
    s = const ToggleNote()(s, 2, 1);
    s = const ToggleNote()(s, 2, 9);
    s = const PlaceNumber()(s, 3, 1); // errado: conta erro
    s = const PlaceNumber()(s, 5, 8);
    s = const UndoMove()(s);
    return const PauseGame()(s, const Duration(minutes: 4, seconds: 12));
  }();

  test('ida e volta preserva a partida inteira', () {
    final json = jsonDecode(jsonEncode(GameSessionCodec.encode(played)));
    final back = GameSessionCodec.decode(json);
    expect(back, played);
    expect(back.board[2].noteList, [1, 9]);
    expect(back.mistakes, 1);
    expect(back.elapsed, const Duration(minutes: 4, seconds: 12));
    expect(back.undoStack.length, played.undoStack.length);
    expect(back.redoStack.length, 1);
    expect(back.isPaused, isTrue);
  });

  test('grava a versão do esquema e um formato compacto', () {
    final json = GameSessionCodec.encode(played);
    expect(json['schemaVersion'], 1);
    final board = json['board']! as Map<String, Object?>;
    expect((board['v']! as String).length, 81);
    expect((board['v']! as String).substring(0, 9), '53.17....');
    expect(board['n'], {'2': 0x101});
  });

  group('recusa arquivos inválidos', () {
    Map<String, Object?> valid() =>
        jsonDecode(jsonEncode(GameSessionCodec.encode(played)))
            as Map<String, Object?>;

    final cases = <String, Object? Function()>{
      'não é objeto': () => [1, 2],
      'versão futura': () => valid()..['schemaVersion'] = 2,
      'sem versão': () => valid()..remove('schemaVersion'),
      'nível desconhecido': () => valid()..['difficulty'] = 'insano',
      'solução curta': () => valid()..['solution'] = '123',
      'solução com vazio': () =>
          valid()..['solution'] = '.${puzzleSolution.join().substring(1)}',
      'erros negativos': () => valid()..['mistakes'] = -1,
      'tipo errado': () => valid()..['isPaused'] = 'sim',
      'pistas inválidas': () =>
          valid()
            ..['board'] = {'v': '.' * 81, 'g': '2' * 81, 'n': <String, int>{}},
      'caractere inválido': () =>
          valid()
            ..['board'] = {'v': 'x' * 81, 'g': '0' * 81, 'n': <String, int>{}},
      'pista sem valor': () =>
          valid()
            ..['board'] = {'v': '.' * 81, 'g': '1' * 81, 'n': <String, int>{}},
      'máscara inválida': () => valid()
        ..['board'] = {
          'v': '.' * 81,
          'g': '0' * 81,
          'n': {'0': 4096},
        },
    };
    for (final MapEntry(key: name, value: build) in cases.entries) {
      test(name, () {
        expect(
          () => GameSessionCodec.decode(build()),
          throwsA(isA<SaveFormatException>()),
        );
      });
    }
  });
}
