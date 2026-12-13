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

  File unreadableFile() =>
      File('${dir.path}/${FileGameRepository.unreadableFileName}');

  test('arquivo corrompido é guardado à parte, não apagado', () async {
    const text = '{"schemaVersion": 1, "board":';
    savedFile().writeAsStringSync(text);
    final result = await repo.load();
    expect(result.isOk, isTrue);
    expect(result.valueOrNull, isNull);
    expect(savedFile().existsSync(), isFalse);
    expect(unreadableFile().readAsStringSync(), text);
  });

  test('versão mais nova do formato também é guardada à parte', () async {
    savedFile().writeAsStringSync('{"schemaVersion": 99}');
    expect((await repo.load()).valueOrNull, isNull);
    expect(unreadableFile().existsSync(), isTrue);
  });

  group('concorrência (AR-01, AR-02)', () {
    final sessions = [
      for (var i = 0; i < 20; i++)
        newSession().copyWith(elapsed: Duration(seconds: i)),
    ];

    test(
      'gravações simultâneas: o arquivo fica íntegro com a última',
      () async {
        for (var round = 0; round < 10; round++) {
          final results = await Future.wait([
            for (final s in sessions) repo.save(s),
          ]);
          expect(results.every((r) => r.isOk), isTrue);
          final loaded = await FileGameRepository(dir).load();
          expect(loaded.valueOrNull, sessions.last);
        }
        final leftovers = dir.listSync().where((f) => f.path.endsWith('.tmp'));
        expect(leftovers, isEmpty);
      },
    );

    test('gravações seguidas se juntam: só a mais nova é escrita', () async {
      final writes = <Future<Object?>>[for (final s in sessions) repo.save(s)];
      await Future.wait(writes);
      expect((await repo.load()).valueOrNull, sessions.last);
    });

    test('remoção depois de uma gravação em andamento vence', () async {
      for (var round = 0; round < 10; round++) {
        final save = repo.save(sessions[round]);
        final clear = repo.clear();
        await Future.wait([save, clear]);
        expect(savedFile().existsSync(), isFalse, reason: 'rodada $round');
        expect((await repo.load()).valueOrNull, isNull);
      }
    });

    test('gravação pedida depois da remoção é mantida', () async {
      final clear = repo.clear();
      final save = repo.save(sessions[3]);
      await Future.wait([clear, save]);
      expect((await repo.load()).valueOrNull, sessions[3]);
    });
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
