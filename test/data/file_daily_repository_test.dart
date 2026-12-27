import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku/data/repositories/file_daily_repository.dart';
import 'package:sudoku/data/repositories/file_game_repository.dart';
import 'package:sudoku/data/repositories/file_stats_repository.dart';
import 'package:sudoku/domain/core/result.dart';
import 'package:sudoku/domain/entities/daily_progress.dart';
import 'package:sudoku/domain/entities/daily_puzzle.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/repositories/daily_repository.dart';
import 'package:sudoku/domain/repositories/game_repository.dart';
import 'package:sudoku/domain/usecases/complete_game.dart';
import 'package:sudoku/domain/usecases/open_daily_calendar.dart';
import 'package:sudoku/domain/usecases/open_daily_puzzle.dart';
import 'package:sudoku/domain/usecases/place_number.dart';

import '../support/fakes.dart';

/// O app morre antes de apagar a partida concluída.
class _NeverClears implements GameRepository {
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
  final date = DailyDate(2026, 12, 27);
  final hard = DailyPuzzle(date, Difficulty.hard);
  late Directory dir;
  late FileDailyRepository repo;
  late File file;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('sudoku_daily_');
    repo = FileDailyRepository(dir);
    file = File('${dir.path}/daily.json');
  });

  tearDown(() => dir.deleteSync(recursive: true));

  File gameFile(DailyPuzzle p) => File('${dir.path}/daily/$p.json');

  Future<Result<GameSession>> open(DailyRepository r, DailyPuzzle p) =>
      OpenDailyPuzzle(r, FakeDailySource(), FakeToday())(p);

  GameSession solve(GameSession s) => const PlaceNumber()(s, 2, 4);

  Future<Result<void>> finish(
    DailyRepository r,
    FileStatsRepository stats,
    DailyPuzzle p,
    GameSession session, {
    GameRepository? games,
  }) => CompleteGame(
    games ?? r.gameOf(p),
    stats,
    mark: (counted) => r.complete(p, after: counted),
  )(solve(session), const Duration(minutes: 3))!.cleared;

  test('sem nada salvo: vazio, sem criar arquivos', () async {
    expect((await repo.load()).valueOrNull, DailyProgress());
    expect(await repo.savedOn(date), isEmpty);
    expect(dir.listSync(), isEmpty);
  });

  test('formato documentado, e lê de volta', () async {
    final after = Future<void>.value();
    await repo.complete(hard, after: after);
    await repo.complete(DailyPuzzle(date, Difficulty.easy), after: after);
    await repo.complete(
      DailyPuzzle(DailyDate(2026, 12, 3), Difficulty.expert),
      after: after,
    );
    expect(
      file.readAsStringSync(),
      '{"schemaVersion":1,"days":{"2026-12-03":8,"2026-12-27":5}}',
    );
    final back = (await FileDailyRepository(dir).load()).valueOrNull!;
    expect(back.on(date), {Difficulty.easy, Difficulty.hard});
    expect(back.isDone(DailyPuzzle(date, Difficulty.medium)), isFalse);
  });

  test('ler logo depois de marcar já traz a marca', () async {
    final marking = repo.complete(
      hard,
      after: Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    final progress = (await repo.load()).valueOrNull!;
    expect(progress.isDone(hard), isTrue);
    await marking;
  });

  for (final (name, text) in [
    ('cortado', '{"schemaVersion":1,"da'),
    ('versão mais nova', '{"schemaVersion":2,"days":{}}'),
    ('data inexistente', '{"schemaVersion":1,"days":{"2027-02-29":1}}'),
    ('nível desconhecido', '{"schemaVersion":1,"days":{"2027-02-28":16}}'),
    ('tipo errado', '{"schemaVersion":1,"days":[]}'),
  ]) {
    test('dias ilegíveis ($name): cópia guardada, partidas intactas', () async {
      await open(repo, hard);
      final bytes = gameFile(hard).readAsBytesSync();
      file.writeAsStringSync(text);
      expect((await repo.load()).valueOrNull, DailyProgress(const {}, true));
      expect(
        File('${dir.path}/daily.unreadable.json').readAsStringSync(),
        text,
      );
      expect(gameFile(hard).readAsBytesSync(), bytes);
      expect(await repo.savedOn(date), {Difficulty.hard});
    });
  }

  test('dias ilegíveis: avisa uma vez, também depois de reabrir', () async {
    file.writeAsStringSync('{');
    final open = OpenDailyCalendar(repo);
    expect((await open()).valueOrNull!.restarted, isTrue);
    expect((await open()).valueOrNull!.restarted, isFalse);
    final again = OpenDailyCalendar(FileDailyRepository(dir));
    expect((await again()).valueOrNull!.restarted, isFalse);
  });

  test('concluir um dia antes de ver o calendário não perde o aviso', () async {
    file.writeAsStringSync('{');
    await repo.complete(hard, after: Future<void>.value());
    final progress = (await OpenDailyCalendar(
      FileDailyRepository(dir),
    )()).valueOrNull!;
    expect(progress.restarted, isTrue);
    expect(progress.isDone(hard), isTrue);
  });

  test('a partida normal e a de cada dia ficam em arquivos próprios', () async {
    final normal = FileGameRepository(dir);
    await normal.save(newSession());
    final normalFile = File('${dir.path}/${FileGameRepository.fileName}');
    final yesterday = DailyPuzzle(DailyDate(2026, 12, 26), Difficulty.hard);
    final other = DailyPuzzle(date, Difficulty.easy);
    final stats = FileStatsRepository(dir);

    final today = (await open(repo, hard)).valueOrNull!;
    await open(repo, yesterday);
    await open(repo, other);
    final kept = {
      for (final f in [normalFile, gameFile(yesterday), gameFile(other)])
        f: f.readAsBytesSync(),
    };

    // Terminar a de hoje não muda nenhuma das outras.
    await finish(repo, stats, hard, today);
    expect(gameFile(hard).existsSync(), isFalse);
    for (final MapEntry(key: f, value: bytes) in kept.entries) {
      expect(f.readAsBytesSync(), bytes, reason: f.path);
    }

    // Nem descartar a normal muda as do diário.
    final before = gameFile(yesterday).readAsBytesSync();
    await normal.clear();
    expect(gameFile(yesterday).readAsBytesSync(), before);

    // Tudo volta depois de reabrir o app.
    final reopened = FileDailyRepository(dir);
    expect(await reopened.savedOn(yesterday.date), {Difficulty.hard});
    expect(await reopened.savedOn(date), {Difficulty.easy});
    expect((await reopened.load()).valueOrNull!.on(date), {Difficulty.hard});
  });

  test('continuar não gera outro tabuleiro nem perde jogadas', () async {
    final source = FakeDailySource();
    final use = OpenDailyPuzzle(repo, source, FakeToday());
    final first = (await use(hard)).valueOrNull!;
    final played = const PlaceNumber()(first, 2, 5);
    await repo.gameOf(hard).save(played);
    final again = (await OpenDailyPuzzle(
      FileDailyRepository(dir),
      source,
      FakeToday(),
    )(hard)).valueOrNull;
    expect(again, played);
    expect(source.requested, [hard]);
  });

  test('só abre dias já chegados, desde o mês do lançamento', () async {
    for (final d in [DailyDate(2026, 12, 28), DailyDate(2026, 11, 30)]) {
      final result = await open(repo, DailyPuzzle(d, Difficulty.easy));
      expect(result, isA<Err<GameSession>>(), reason: '$d');
      expect((result as Err).error, isA<DailyNotOpen>());
    }
    expect(dir.listSync(), isEmpty);
    expect(
      (await open(
        repo,
        const DailyPuzzle(DailyDate.first, Difficulty.easy),
      )).isOk,
      isTrue,
    );
  });

  group('soma nas estatísticas uma vez só', () {
    late FileStatsRepository stats;

    setUp(() => stats = FileStatsRepository(dir));

    Future<int> count() async =>
        (await stats.load()).valueOrNull![Difficulty.hard].completed;

    test('concluir conta e fecha o tabuleiro', () async {
      final session = (await open(repo, hard)).valueOrNull!;
      await finish(repo, stats, hard, session);
      expect(await count(), 1);
      final again = await open(repo, hard);
      expect((again as Err).error, isA<DailyNotOpen>());
      expect(await count(), 1);
    });

    test('app morto antes de apagar: o dia já está concluído', () async {
      final session = (await open(repo, hard)).valueOrNull!;
      await finish(
        repo,
        stats,
        hard,
        session,
        games: _NeverClears(repo.gameOf(hard)),
      );
      final reopened = FileDailyRepository(dir);
      expect((await reopened.load()).valueOrNull!.isDone(hard), isTrue);
      expect((await open(reopened, hard)).isOk, isFalse);
      expect(await count(), 1);
    });

    test('app morto entre contar e marcar: dá para terminar de novo, sem '
        'contar outra vez', () async {
      final session = (await open(repo, hard)).valueOrNull!;
      await stats.update((s) => s.record(solve(session)));

      final reopened = FileDailyRepository(dir);
      final back = (await open(reopened, hard)).valueOrNull!;
      expect(back, session);
      await finish(reopened, stats, hard, back);
      expect(await count(), 1);
      expect((await reopened.load()).valueOrNull!.isDone(hard), isTrue);
    });

    test('sem conseguir marcar o dia, a partida não é apagada', () async {
      final session = (await open(repo, hard)).valueOrNull!;
      final failing = FakeDailyRepository()..fail = true;
      final result = await CompleteGame(
        repo.gameOf(hard),
        stats,
        mark: (counted) => failing.complete(hard, after: counted),
      )(solve(session), Duration.zero)!.cleared;
      expect(result.isOk, isFalse);
      expect(await repo.savedOn(date), {Difficulty.hard});
      expect(await count(), 1);
    });
  });

  test('o arquivo da partida usa o formato da partida normal', () async {
    await open(repo, hard);
    final json =
        jsonDecode(gameFile(hard).readAsStringSync()) as Map<String, Object?>;
    expect(json['schemaVersion'], 2);
    expect(json['difficulty'], 'hard');
  });
}
