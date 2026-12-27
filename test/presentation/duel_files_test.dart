import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku/data/repositories/file_daily_repository.dart';
import 'package:sudoku/data/repositories/file_duel_repository.dart';
import 'package:sudoku/data/repositories/file_game_repository.dart';
import 'package:sudoku/data/repositories/file_stats_repository.dart';
import 'package:sudoku/data/services/engine_puzzle_checker.dart';
import 'package:sudoku/data/services/engine_technique_finder.dart';
import 'package:sudoku/domain/entities/daily_puzzle.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/duel.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/usecases/duel_actions.dart';
import 'package:sudoku/presentation/controllers/duel_clock.dart';
import 'package:sudoku/presentation/controllers/duel_controller.dart';
import 'package:sudoku/presentation/controllers/game_controller.dart';
import 'package:sudoku/presentation/controllers/game_place.dart';
import 'package:sudoku/presentation/di.dart';

import '../support/fakes.dart';

/// Com arquivos de verdade: o duelo não muda um byte da partida normal, dos
/// diários nem do calendário.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;
  late FakeClock clock;
  late FakeBootClock boot;
  late ProviderContainer root;
  late GameSession normal;

  final today = DailyDate(2026, 12, 27);
  final playing = DailyPuzzle(today, Difficulty.easy);
  final other = DailyPuzzle(DailyDate(2026, 12, 20), Difficulty.expert);
  final done = DailyPuzzle(DailyDate(2026, 12, 21), Difficulty.hard);

  /// Todos os arquivos, menos os do duelo e o das estatísticas.
  Map<String, List<int>> snapshot() {
    final files =
        {
          for (final file in dir.listSync(recursive: true).whereType<File>())
            file.path.substring(dir.path.length + 1): file.readAsBytesSync(),
        }..removeWhere(
          (name, _) => name.startsWith('duel') || name == 'stats.json',
        );
    expect(files, hasLength(4), reason: '${files.keys}');
    return files;
  }

  Map<String, Object?> stats() =>
      jsonDecode(File('${dir.path}/stats.json').readAsStringSync())
          as Map<String, Object?>;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('sudoku_duel_files_');
    clock = FakeClock();
    boot = FakeBootClock();
    final games = FileGameRepository(dir);
    final daily = FileDailyRepository(dir);
    // Jogadas, rascunhos e desfazer: nada disso pode ser regravado diferente.
    final start = newSession(difficulty: Difficulty.hard);
    normal = start.applyMove(start.board.placeAndClearPeerNotes(2, 4));
    await games.save(normal);
    await daily.gameOf(playing).save(newSession(difficulty: Difficulty.easy));
    await daily.gameOf(other).save(newSession(difficulty: Difficulty.expert));
    await daily.complete(done, after: Future.value());
    await FileStatsRepository(dir).update((s) => s.record(almostSolved()));
    root = ProviderContainer(
      overrides: [
        gameRepositoryProvider.overrideWithValue(games),
        statsRepositoryProvider.overrideWithValue(FileStatsRepository(dir)),
        dailyRepositoryProvider.overrideWithValue(daily),
        duelRepositoryProvider.overrideWithValue(FileDuelRepository(dir)),
        puzzleGeneratorProvider.overrideWithValue(FakePuzzleGenerator()),
        puzzleCheckerProvider.overrideWithValue(
          const EnginePuzzleChecker(useIsolate: false),
        ),
        techniqueFinderProvider.overrideWithValue(
          const EngineTechniqueFinder(),
        ),
        clockProvider.overrideWithValue(clock),
        bootClockProvider.overrideWithValue(boot),
        initialGameProvider.overrideWithValue(normal),
      ],
    )..listen(gameControllerProvider, (_, _) {});
  });

  tearDown(() {
    root.dispose();
    dir.deleteSync(recursive: true);
  });

  void advance(Duration d) {
    clock.advance(d);
    boot.advance(d);
  }

  /// Começa um duelo e abre a partida dele, como a tela faz.
  Future<(String, ProviderContainer)> openDuel() async {
    final duels = root.read(duelControllerProvider.notifier);
    final id = (await duels.create(Difficulty.hard)).valueOrNull!;
    expect(await duels.start(id), StartOutcome.started);
    advance(Duel.countdown);
    final opened = (await duels.resume(id)).valueOrNull!;
    final scope = ProviderContainer(
      parent: root,
      overrides: isolatedGame(
        place: GamePlace.duel(id),
        games: TimedDuelGame(root.read(duelRepositoryProvider), boot, id),
        session: opened.session,
        clock: DuelClock(clock)..sync(opened.elapsed),
      ),
    )..listen(gameControllerProvider, (_, _) {});
    return (id, scope);
  }

  void solve(ProviderContainer scope) {
    final c = scope.read(gameControllerProvider.notifier);
    for (var i = 0; i < 81; i++) {
      if (puzzleGivens[i] != 0) continue;
      c
        ..selectCell(i)
        ..inputNumber(puzzleSolution[i]);
    }
  }

  test('jogar um duelo até o fim não muda nenhum outro arquivo', () async {
    final before = snapshot();
    final statsBefore = stats();
    expect(before.keys, {
      'saved_game.json',
      'daily.json',
      'daily/$playing.json',
      'daily/$other.json',
    });
    final (id, scope) = await openDuel();
    final c = scope.read(gameControllerProvider.notifier)
      ..selectCell(2)
      ..inputNumber(1);
    // A gravação é adiada e, numa máquina ocupada, pode demorar mais.
    final saved = File('${dir.path}/duel_game.json');
    for (var i = 0; i < 100 && !saved.existsSync(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    expect(saved.existsSync(), isTrue);
    expect(snapshot(), before);

    advance(const Duration(seconds: 61));
    solve(scope);
    await c.finished;
    final duel = root.read(duelControllerProvider).value!.valueOrNull![id]!;
    expect(duel.mine!.time, const Duration(seconds: 61));
    expect(duel.mine!.mistakes, 1);
    scope.dispose();
    expect(snapshot(), before);
    expect(File('${dir.path}/duel_game.json').existsSync(), isFalse);
    // Nas estatísticas, só o bloco dos duelos é novo.
    final after = stats();
    expect((after.remove('duels')! as Map)['best'], {'hard': 61000});
    expect(after, statsBefore);
    // A partida normal na memória também é a mesma.
    expect(root.read(gameControllerProvider)!.session.board, normal.board);
  });

  test('desistir também não', () async {
    final before = snapshot();
    final (id, scope) = await openDuel();
    scope.read(gameControllerProvider.notifier)
      ..selectCell(2)
      ..inputNumber(4);
    // Desiste com uma jogada ainda por gravar.
    await root.read(duelControllerProvider.notifier).giveUp(id, mistakes: 0);
    scope.dispose();
    await Future<void>.delayed(GameController.saveDelay * 1.5);
    expect(snapshot(), before);
    expect(File('${dir.path}/duel_game.json').existsSync(), isFalse);
  });

  test('as três partidas abertas ao mesmo tempo ficam separadas', () async {
    final (_, duel) = await openDuel();
    final dailyRepo = root.read(dailyRepositoryProvider);
    final daily = ProviderContainer(
      parent: root,
      overrides: isolatedGame(
        place: GamePlace.daily(playing),
        games: dailyRepo.gameOf(playing),
        session: (await dailyRepo.gameOf(playing).load()).valueOrNull!,
      ),
    )..listen(gameControllerProvider, (_, _) {});
    root.read(gameControllerProvider.notifier).resume();
    for (final (container, cell, value) in [
      (root, 3, 6),
      (daily, 5, 8),
      (duel, 6, 9),
    ]) {
      container.read(gameControllerProvider.notifier)
        ..selectCell(cell)
        ..inputNumber(value);
    }
    await Future<void>.delayed(GameController.saveDelay * 1.5);
    Future<List<int>> filled(FileGameRepository file) async {
      final session = (await file.load()).valueOrNull!;
      return [
        for (final i in [2, 3, 5, 6]) session.board[i].value,
      ];
    }

    expect(await filled(FileGameRepository(dir)), [4, 6, 0, 0]);
    expect(
      await filled(
        FileGameRepository(
          Directory('${dir.path}/daily'),
          name: '$playing.json',
        ),
      ),
      [0, 0, 8, 0],
    );
    expect(await filled(FileGameRepository(dir, name: 'duel_game.json')), [
      0,
      0,
      0,
      9,
    ]);
    // Só o duelo correu com o app escondido.
    duel.read(gameControllerProvider.notifier).pause();
    daily.read(gameControllerProvider.notifier).pause();
    root.read(gameControllerProvider.notifier).pause();
    expect(
      [
        for (final c in [root, daily, duel])
          c.read(gameControllerProvider)!.session.isPaused,
      ],
      [true, true, false],
    );
    daily.dispose();
    duel.dispose();
  });
}
