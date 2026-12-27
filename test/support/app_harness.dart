import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/app/app.dart';
import 'package:sudoku/data/services/engine_mode_puzzles.dart';
import 'package:sudoku/data/services/engine_puzzle_checker.dart';
import 'package:sudoku/data/services/engine_technique_finder.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/entities/settings.dart';
import 'package:sudoku/presentation/di.dart';
import 'package:sudoku/presentation/feedback_service.dart';
import 'package:sudoku/presentation/widgets/sudoku_board.dart';

import 'fakes.dart';

/// Feedback que só conta as chamadas.
class RecordingFeedback extends FeedbackService {
  new();

  int taps = 0;
  int mistakes = 0;
  int completions = 0;
  int rejections = 0;

  @override
  void tap(Settings s) => taps++;

  @override
  void mistake(Settings s) => mistakes++;

  @override
  void completed(Settings s) => completions++;

  @override
  void rejected(Settings s) => rejections++;
}

/// Dependências falsas de um teste de widget.
class Harness {
  new({
    this.saved,
    Settings settings = Settings.defaults,
    FakePuzzleGenerator? generator,
    this.wallpaperColor,
  }) : generator = generator ?? FakePuzzleGenerator() {
    settingsRepo.stored = settings;
    gameRepo.stored = saved;
  }

  final GameSession? saved;
  final Color? wallpaperColor;
  final FakePuzzleGenerator generator;
  final gameRepo = FakeGameRepository();
  final settingsRepo = FakeSettingsRepository();
  final statsRepo = FakeStatsRepository();
  final dailyRepo = FakeDailyRepository();
  final dailySource = FakeDailySource();
  final today = FakeToday();
  final modeRepo = FakeModeRepository();
  final duelRepo = FakeDuelRepository();
  final bootClock = FakeBootClock();
  final sharer = FakeTextSharer();
  final scanner = FakeQrScanner();
  final feedback = RecordingFeedback();
  final clock = FakeClock();

  Future<void> pump(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          gameRepositoryProvider.overrideWithValue(gameRepo),
          settingsRepositoryProvider.overrideWithValue(settingsRepo),
          statsRepositoryProvider.overrideWithValue(statsRepo),
          dailyRepositoryProvider.overrideWithValue(dailyRepo),
          dailyPuzzleSourceProvider.overrideWithValue(dailySource),
          todayProvider.overrideWithValue(today),
          modeRepositoryProvider.overrideWithValue(modeRepo),
          modePuzzlesProvider.overrideWithValue(
            const EngineModePuzzles(useIsolate: false),
          ),
          duelRepositoryProvider.overrideWithValue(duelRepo),
          puzzleCheckerProvider.overrideWithValue(
            const EnginePuzzleChecker(useIsolate: false),
          ),
          bootClockProvider.overrideWithValue(bootClock),
          qrScannerProvider.overrideWithValue(scanner),
          textSharerProvider.overrideWithValue(sharer),
          puzzleGeneratorProvider.overrideWithValue(generator),
          techniqueFinderProvider.overrideWithValue(
            const EngineTechniqueFinder(),
          ),
          wallpaperColorProvider.overrideWithValue(wallpaperColor),
          clockProvider.overrideWithValue(clock),
          feedbackServiceProvider.overrideWithValue(feedback),
          initialSettingsProvider.overrideWithValue(settingsRepo.stored),
          initialGameProvider.overrideWithValue(saved),
        ],
        child: const SudokuApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Deixa o tempo passar em todos os relógios, um segundo por vez.
  Future<void> wait(WidgetTester tester, Duration time) async {
    for (var left = time; left > Duration.zero;) {
      const second = Duration(seconds: 1);
      final step = left < second ? left : second;
      clock.advance(step);
      bootClock.advance(step);
      await tester.pump(step);
      left -= step;
    }
    await tester.pump();
  }

  /// O contêiner do Riverpod da árvore montada por [pump].
  ProviderContainer container(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(SudokuApp)));
}

/// Toca a célula [index] do tabuleiro.
Future<void> tapCell(WidgetTester tester, int index) async {
  final rect = tester.getRect(find.byKey(SudokuBoard.boardKey));
  final cell = rect.width / 9;
  await tester.tapAt(
    rect.topLeft + Offset((index % 9 + 0.5) * cell, (index ~/ 9 + 0.5) * cell),
  );
  await tester.pump();
}

/// Rótulo de acessibilidade da célula, que descreve o conteúdo.
SemanticsFinder cellLabel(String text) => find.semantics.byLabel(text);
