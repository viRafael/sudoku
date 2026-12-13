import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku/data/repositories/file_game_repository.dart';
import 'package:sudoku/domain/core/result.dart';
import 'package:sudoku/domain/usecases/place_number.dart';

import '../support/fakes.dart';

void main() {
  late Directory dir;
  late FileGameRepository repo;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('sudoku_test_');
    repo = FileGameRepository(dir);
  });

  tearDown(() => dir.deleteSync(recursive: true));

  File savedFile() => File('${dir.path}/${FileGameRepository.fileName}');

  test('sem arquivo: nenhuma partida', () async {
    expect((await repo.load()).valueOrNull, isNull);
    expect((await repo.load()).isOk, isTrue);
  });

  test('salva e carrega a partida', () async {
    final s = const PlaceNumber()(newSession(), 2, 4);
    expect((await repo.save(s)).isOk, isTrue);
    expect(savedFile().existsSync(), isTrue);
    expect((await FileGameRepository(dir).load()).valueOrNull, s);
  });

  test('salvar de novo substitui a partida', () async {
    await repo.save(newSession());
    final s = const PlaceNumber()(newSession(), 2, 4);
    await repo.save(s);
    expect((await repo.load()).valueOrNull, s);
    expect(
      File('${savedFile().path}.tmp').existsSync(),
      isFalse,
      reason: 'o temporário é renomeado',
    );
  });

  test('clear apaga o arquivo', () async {
    await repo.save(newSession());
    expect((await repo.clear()).isOk, isTrue);
    expect(savedFile().existsSync(), isFalse);
    expect((await repo.load()).valueOrNull, isNull);
    expect((await repo.clear()).isOk, isTrue, reason: 'idempotente');
  });

  test('arquivo corrompido é descartado', () async {
    savedFile().writeAsStringSync('{"schemaVersion": 1, "board":');
    final result = await repo.load();
    expect(result.isOk, isTrue);
    expect(result.valueOrNull, isNull);
    expect(savedFile().existsSync(), isFalse);
  });

  test('versão desconhecida é descartada', () async {
    savedFile().writeAsStringSync('{"schemaVersion": 99}');
    expect((await repo.load()).valueOrNull, isNull);
    expect(savedFile().existsSync(), isFalse);
  });

  test('falha de gravação vira Err, sem exceção', () async {
    // Um arquivo no lugar do diretório impede a criação.
    final blocker = File('${dir.path}/bloqueio')..writeAsStringSync('x');
    final broken = FileGameRepository(Directory(blocker.path));
    final result = await broken.save(newSession());
    expect(result, isA<Err<void>>());
  });

  test('cria o diretório se ainda não existir', () async {
    final nested = FileGameRepository(Directory('${dir.path}/a/b'));
    expect((await nested.save(newSession())).isOk, isTrue);
    expect((await nested.load()).valueOrNull, newSession());
  });
}
