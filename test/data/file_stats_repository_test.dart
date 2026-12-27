import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku/data/repositories/file_game_repository.dart';
import 'package:sudoku/data/repositories/file_stats_repository.dart';
import 'package:sudoku/domain/core/result.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/entities/game_stats.dart';
import 'package:sudoku/domain/repositories/game_repository.dart';
import 'package:sudoku/domain/usecases/complete_game.dart';
import 'package:sudoku/domain/usecases/place_number.dart';
import 'package:sudoku/domain/usecases/resume_saved_game.dart';

import '../support/fakes.dart';

/// O app morre depois de contar a partida: a remoção nunca acontece.
class _DiesBeforeClear implements GameRepository {
  new(this._real);

  final GameRepository _real;

  @override
  Future<Result<GameSession?>> load() => _real.load();

  @override
  Future<Result<void>> save(GameSession session) => _real.save(session);

  @override
  Future<Result<void>> clear() async => const Ok(null);
}

void main() {
  late Directory dir;
  late FileStatsRepository repo;
  late File file;
  late File unreadable;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('sudoku_stats_');
    repo = FileStatsRepository(dir);
    file = File('${dir.path}/${FileStatsRepository.fileName}');
    unreadable = File('${dir.path}/stats.unreadable.json');
  });

  tearDown(() => dir.deleteSync(recursive: true));

  GameSession solve(GameSession s) => const PlaceNumber()(s, 2, 4);

  test('nenhuma partida: vazio, sem criar arquivo', () async {
    expect((await repo.load()).valueOrNull, GameStats());
    expect(dir.listSync(), isEmpty);
  });

  test('grava e lê de volta, com o formato documentado', () async {
    final timed = solve(almostSolved())
        .copyWith(elapsed: const Duration(minutes: 3, milliseconds: 250));
    final hinted = newSession(difficulty: Difficulty.hard)
        .copyWith(elapsed: const Duration(minutes: 20), hintsUsed: 2);
    await repo.update((s) => s.record(timed).record(hinted));

    final json = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
    expect(json['schemaVersion'], 1);
    expect(json['levels'], {
      'easy': {'done': 1, 'timed': 1, 'sumMs': 180250, 'bestMs': 180250},
      'hard': {'done': 1, 'timed': 0, 'sumMs': 0},
    });
    expect(json['recent'], hasLength(2));
    expect(json.containsKey('restarted'), isFalse);

    final back = (await FileStatsRepository(dir).load()).valueOrNull!;
    expect(back[Difficulty.easy].best, timed.elapsed);
    expect(back[Difficulty.hard].completed, 1);
  });

  test('atualizações simultâneas somam todas', () async {
    await Future.wait([
      for (var i = 0; i < 6; i++)
        repo.update(
          (s) => s.record(
            GameSession.start(
              difficulty: Difficulty.easy,
              givens: List.of(puzzleSolution)..[i] = 0,
              solution: puzzleSolution,
            ),
          ),
        ),
    ]);
    final stats = (await repo.load()).valueOrNull!;
    expect(stats[Difficulty.easy].completed, 6);
  });

  group('arquivo ilegível', () {
    const valid =
        '{"schemaVersion":1,"levels":{"hard":{"done":2,"timed":1,'
        '"sumMs":9,"bestMs":9}},"recent":[]}';
    for (final (name, text) in [
      ('cortado', '{"schemaVersion": 1, "lev'),
      ('vazio', ''),
      ('versão mais nova', '{"schemaVersion": 99}'),
      ('nível desconhecido', valid.replaceFirst('hard', 'insane')),
      ('mais tempos que partidas', valid.replaceFirst('"done":2', '"done":0')),
      ('negativo', valid.replaceFirst('"sumMs":9', '"sumMs":-9')),
      (
        'melhor maior que a soma',
        valid.replaceFirst('"bestMs":9', '"bestMs":10'),
      ),
      for (final (name, duels) in [
        ('vitórias negativas', '"won":-1,"lost":0,"best":{},"recent":[]'),
        ('tempo negativo', '"won":1,"lost":0,"best":{"hard":-1},"recent":[]'),
        ('nível desconhecido', '"won":1,"lost":0,"best":{"x":1},"recent":[]'),
        ('campo ausente', '"won":1'),
      ])
        (
          'duelos: $name',
          valid.replaceFirst('"recent"', '"duels":{$duels},"recent"'),
        ),
      ('tipo errado', valid.replaceFirst('"recent":[]', '"recent":[1]')),
    ]) {
      test('$name: guarda a cópia, recomeça e avisa', () async {
        file.writeAsStringSync(text);
        final stats = (await repo.load()).valueOrNull!;
        expect(stats.isEmpty, isTrue);
        expect(stats.restarted, isTrue);
        expect(unreadable.readAsStringSync(), text);
        expect(file.existsSync(), isFalse);
      });
    }

    test('o exemplo válido abre', () async {
      file.writeAsStringSync(
        valid.replaceFirst(
          '"recent"',
          '"duels":{"won":1,"lost":0,"best":{"hard":1},"recent":[]},"recent"',
        ),
      );
      expect((await repo.load()).valueOrNull!.duels.won, 1);
      file.writeAsStringSync(valid);
      expect((await repo.load()).valueOrNull![Difficulty.hard].completed, 2);
    });

    test('encontrado ao concluir: a partida é contada e salva', () async {
      final games = FileGameRepository(dir);
      await games.save(almostSolved());
      file.writeAsStringSync('lixo');
      final done = CompleteGame(games, repo)(
        solve(almostSolved()),
        const Duration(minutes: 2),
      )!;
      expect((await done.cleared).isOk, isTrue);
      expect((await games.load()).valueOrNull, isNull);
      expect(unreadable.readAsStringSync(), 'lixo');
      // Outra instância, como depois de reabrir o app: o aviso não se perdeu.
      final stats = (await FileStatsRepository(dir).load()).valueOrNull!;
      expect(stats[Difficulty.easy].completed, 1);
      expect(stats.restarted, isTrue);
    });
  });

  test(
    'app morto entre contar e apagar: a partida volta e não conta de novo',
    () async {
      final games = FileGameRepository(dir);
      await games.save(almostSolved());
      final first = CompleteGame(_DiesBeforeClear(games), repo)(
        solve(almostSolved()),
        const Duration(minutes: 5),
      )!;
      await first.cleared;

      // Reabre o app: tudo novo, lendo o disco.
      final games2 = FileGameRepository(dir);
      final stats2 = FileStatsRepository(dir);
      final saved = await ResumeSavedGame(games2)();
      expect(saved, almostSolved(), reason: 'a partida não sumiu');
      final again = CompleteGame(games2, stats2)(
        solve(saved!),
        const Duration(minutes: 1),
      )!;
      await again.cleared;

      expect(await ResumeSavedGame(games2)(), isNull);
      final level = (await stats2.load()).valueOrNull![Difficulty.easy];
      expect(level.completed, 1);
      expect(level.best, const Duration(minutes: 5));
    },
  );

  test('bytes que não são texto contam como arquivo ilegível', () async {
    file.writeAsBytesSync([0xFF, 0xFE, 0x00, 0xC3]);
    await repo.update((s) => s.record(solve(almostSolved())));
    final stats = (await repo.load()).valueOrNull!;
    expect(stats[Difficulty.easy].completed, 1);
    expect(stats.restarted, isTrue);
    expect(unreadable.lengthSync(), 4);
  });

  test('exceção na atualização vira Err e não mexe no arquivo', () async {
    await repo.update((s) => s.record(solve(almostSolved())));
    final before = file.readAsStringSync();
    final result = await repo.update((_) => throw StateError('defeito'));
    expect(result, isA<Err<void>>());
    expect(file.readAsStringSync(), before);
  });

  test('erro de leitura: não grava por cima, e volta quando dá', () async {
    await repo.update((s) => s.record(solve(almostSolved())));
    final before = file.readAsStringSync();
    Process.runSync('chmod', ['000', file.path]);
    addTearDown(() => Process.runSync('chmod', ['600', file.path]));
    final result = await repo.update((s) => s.record(newSession()));
    expect(result, isA<Err<void>>());
    Process.runSync('chmod', ['600', file.path]);
    expect(file.readAsStringSync(), before);
    expect(unreadable.existsSync(), isFalse);

    await repo.update((s) => s.record(newSession()));
    final stats = (await repo.load()).valueOrNull!;
    expect(stats[Difficulty.easy].completed, 1);
    expect(stats[Difficulty.medium].completed, 1);
  });
}
