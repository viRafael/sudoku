import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku/data/repositories/file_game_repository.dart';
import 'package:sudoku/domain/usecases/fill_notes.dart';
import 'package:sudoku/domain/usecases/place_number.dart';
import 'package:sudoku/domain/usecases/request_hint.dart';
import 'package:sudoku/domain/usecases/toggle_note.dart';
import 'package:sudoku/domain/usecases/undo_move.dart';

import '../support/fakes.dart';

/// `saved_game_v2.json` foi gravado pelo código da tag v1.1.0, com as jogadas
/// abaixo. O arquivo da partida não pode mudar nem um byte: quem atualiza o app
/// precisa abrir a partida que deixou no meio.
void main() {
  final fixture = File('test/fixtures/saved_game_v2.json');
  late Directory dir;
  late File saved;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('sudoku_bytes_');
    saved = File('${dir.path}/${FileGameRepository.fileName}');
  });

  tearDown(() => dir.deleteSync(recursive: true));

  test('abre a partida da v1.1.0 e a grava com os mesmos bytes', () async {
    fixture.copySync(saved.path);
    final session = (await FileGameRepository(dir).load()).valueOrNull;
    expect(session, isNotNull);
    expect(saved.readAsBytesSync(), fixture.readAsBytesSync());

    saved.deleteSync();
    await FileGameRepository(dir).save(session!);
    expect(saved.readAsBytesSync(), fixture.readAsBytesSync());
  });

  test('as mesmas jogadas geram o mesmo arquivo da v1.1.0', () async {
    var s = newSession();
    s = const PlaceNumber()(s, 2, 4);
    s = const PlaceNumber()(s, 3, 5);
    s = const ToggleNote()(s, 10, 2);
    s = const ToggleNote()(s, 10, 7);
    s = const RequestHint()(s, selected: 11).session;
    s = const FillNotes()(s);
    s = const PlaceNumber()(s, 80, 9);
    s = const UndoMove()(const UndoMove()(s));
    s = s.copyWith(
      elapsed: const Duration(milliseconds: 252345),
      isPaused: true,
    );
    await FileGameRepository(dir).save(s);
    expect(saved.readAsBytesSync(), fixture.readAsBytesSync());
    expect(dir.listSync(), hasLength(1), reason: 'nenhum outro arquivo');
  });
}
