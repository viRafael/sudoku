import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku/data/repositories/file_daily_repository.dart';
import 'package:sudoku/data/repositories/file_game_repository.dart';
import 'package:sudoku/data/repositories/file_stats_repository.dart';
import 'package:sudoku/data/services/engine_technique_finder.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/presentation/controllers/game_controller.dart';
import 'package:sudoku/presentation/controllers/game_place.dart';
import 'package:sudoku/presentation/di.dart';

import '../support/fakes.dart';

/// Etapa 4 do plano da v1.2.0, com arquivos de verdade: a partida separada
/// não encosta na normal.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;
  late File normalFile;
  late FakeClock clock;
  late ProviderContainer root;
  late List<int> normalBytes;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('sudoku_isolated_');
    normalFile = File('${dir.path}/${FileGameRepository.fileName}');
    clock = FakeClock();
    final games = FileGameRepository(dir);
    final saved = newSession(difficulty: Difficulty.hard);
    await games.save(saved);
    normalBytes = normalFile.readAsBytesSync();
    root = ProviderContainer(
      overrides: [
        gameRepositoryProvider.overrideWithValue(games),
        statsRepositoryProvider.overrideWithValue(FileStatsRepository(dir)),
        dailyRepositoryProvider.overrideWithValue(FileDailyRepository(dir)),
        puzzleGeneratorProvider.overrideWithValue(FakePuzzleGenerator()),
        techniqueFinderProvider.overrideWithValue(
          const EngineTechniqueFinder(),
        ),
        clockProvider.overrideWithValue(clock),
        initialGameProvider.overrideWithValue(saved),
      ],
      // A partida normal existe e está pausada, como quando se sai dela.
    )..listen(gameControllerProvider, (_, _) {});
  });

  tearDown(() {
    root.dispose();
    dir.deleteSync(recursive: true);
  });

  ProviderContainer open(String name, GameSession session) {
    final container = ProviderContainer(
      parent: root,
      overrides: isolatedGame(
        place: const GamePlace(exit: '/x', done: '/x/done'),
        games: FileGameRepository(dir, name: name),
        session: session,
      ),
    )..listen(gameControllerProvider, (_, _) {});
    expect(container.read(gameControllerProvider)!.session.isPaused, isFalse);
    return container;
  }

  Future<GameSession?> read(String name) async =>
      (await FileGameRepository(dir, name: name).load()).valueOrNull;

  test('jogar e concluir não muda a partida normal nem o arquivo', () async {
    final scope = open('a.json', almostSolved());
    final before = root.read(gameControllerProvider);
    final c = scope.read(gameControllerProvider.notifier)
      ..selectCell(2)
      ..inputNumber(5);
    await Future<void>.delayed(GameController.saveDelay * 1.5);
    expect((await read('a.json'))!.board[2].value, 5);

    c
      ..erase()
      ..inputNumber(4);
    expect(scope.read(gameControllerProvider)!.session.isCompleted, isTrue);
    // Espera contar nas estatísticas e apagar.
    while (File('${dir.path}/a.json').existsSync()) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    final stats = (await FileStatsRepository(dir).load()).valueOrNull!;
    expect(stats[Difficulty.easy].completed, 1);

    expect(identical(root.read(gameControllerProvider), before), isTrue);
    expect(normalFile.readAsBytesSync(), normalBytes);
    scope.dispose();
    expect(normalFile.readAsBytesSync(), normalBytes);
  });

  test('sair logo depois da jogada não perde a jogada nem o tempo', () async {
    final scope = open('a.json', newSession());
    clock.advance(const Duration(seconds: 30));
    scope.read(gameControllerProvider.notifier)
      ..selectCell(2)
      ..inputNumber(4);
    expect(File('${dir.path}/a.json').existsSync(), isFalse);
    scope.dispose(); // bem antes dos 400 ms

    while (!File('${dir.path}/a.json').existsSync()) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    final saved = (await read('a.json'))!;
    expect(saved.board[2].value, 4);
    expect(saved.elapsed, const Duration(seconds: 30));
    expect(normalFile.readAsBytesSync(), normalBytes);
  });

  test('descartar o controlador depois de concluir não traz a partida de '
      'volta', () async {
    final scope = open('a.json', almostSolved());
    scope.read(gameControllerProvider.notifier)
      ..selectCell(2)
      ..inputNumber(5)
      ..erase()
      ..inputNumber(4);
    scope.dispose();
    await Future<void>.delayed(GameController.saveDelay * 1.5);
    expect(File('${dir.path}/a.json').existsSync(), isFalse);
  });

  test('aberta com o app fora da tela, a partida separada nasce pausada', () {
    final binding = TestWidgetsFlutterBinding.instance;
    [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
    ].forEach(binding.handleAppLifecycleStateChanged);
    addTearDown(
      () => [
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ].forEach(binding.handleAppLifecycleStateChanged),
    );
    final scope = ProviderContainer(
      parent: root,
      overrides: isolatedGame(
        place: const GamePlace(exit: '/x', done: '/x/done'),
        games: FileGameRepository(dir, name: 'a.json'),
        session: newSession(),
      ),
    );
    addTearDown(scope.dispose);
    expect(scope.read(gameControllerProvider)!.session.isPaused, isTrue);
  });

  test('jogar a partida normal não muda a separada', () async {
    final scope = open('a.json', newSession());
    scope.read(gameControllerProvider.notifier)
      ..selectCell(2)
      ..inputNumber(4)
      ..pause();
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final bytes = File('${dir.path}/a.json').readAsBytesSync();
    scope.dispose();

    root.read(gameControllerProvider.notifier)
      ..resume()
      ..selectCell(3)
      ..inputNumber(6)
      ..pause();
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(normalFile.readAsBytesSync(), isNot(normalBytes));
    expect(File('${dir.path}/a.json').readAsBytesSync(), bytes);
  });
}
