import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/game_mode.dart';
import 'package:sudoku/domain/entities/game_stats.dart';
import 'package:sudoku/domain/entities/settings.dart';
import 'package:sudoku/domain/entities/variant.dart';
import 'package:sudoku/presentation/controllers/game_controller.dart';
import 'package:sudoku/presentation/screens/completion_screen.dart';
import 'package:sudoku/presentation/screens/game_screen.dart';
import 'package:sudoku/presentation/screens/home_screen.dart';
import 'package:sudoku/presentation/screens/modes_screen.dart';
import 'package:sudoku/presentation/screens/stats_screen.dart';
import 'package:sudoku/presentation/screens/variant_screen.dart';
import 'package:sudoku/presentation/widgets/board_painter.dart';
import 'package:sudoku/presentation/widgets/board_semantics.dart';
import 'package:sudoku/presentation/widgets/game_toolbar.dart';
import 'package:sudoku/presentation/widgets/hint_panel.dart';
import 'package:sudoku/presentation/widgets/number_pad.dart';

import '../support/app_harness.dart';
import '../support/fakes.dart';

const _pt = Settings(language: AppLanguage.portugueseBrazil);

Future<void> _tap(WidgetTester tester, Key key) async {
  if (find.byKey(key).evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      find.byKey(key),
      200,
      scrollable: find.byType(Scrollable).last,
    );
  }
  await tester.ensureVisible(find.byKey(key));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(key));
  await tester.pumpAndSettle();
}

Future<void> _open(WidgetTester tester, GameMode mode, Difficulty level) async {
  await _tap(tester, HomeScreen.modesKey);
  await _tap(tester, ModesScreen.modeKey(mode));
  await _tap(tester, VariantScreen.levelKey(level));
}

void main() {
  for (final mode in [GameMode.mini, GameMode.diagonal]) {
    testWidgets('${mode.name}: joga, pede dica, conclui e conta à parte', (
      tester,
    ) async {
      final h = Harness(saved: newSession(), settings: _pt);
      final classic = h.gameRepo.stored;
      await h.pump(tester);
      await _open(tester, mode, Difficulty.easy);
      expect(find.byType(GameScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
      final size = mode.variant.size;
      expect(find.byKey(NumberPad.keyFor(size)), findsOneWidget);
      expect(find.byKey(NumberPad.keyFor(size + 1)), findsNothing);

      final c = ProviderScope.containerOf(
        tester.element(find.byType(GameScreen)),
      ).read(gameControllerProvider.notifier);
      await tester.tap(find.byKey(GameToolbar.hintKey));
      await tester.pumpAndSettle();
      expect(find.byType(HintPanel), findsOneWidget);
      c
        ..closeHint()
        ..fillNotes()
        ..undo();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final session = c.state!.session;
      expect(session.variant, mode.variant);
      for (var i = 0; i < session.solution.length; i++) {
        if (session.board[i].isGiven) continue;
        c
          ..selectCell(i)
          ..inputNumber(session.solution[i]);
      }
      await tester.pumpAndSettle();
      expect(find.byType(CompletionScreen), findsOneWidget);
      expect(find.text('Escolher outro nível'), findsOneWidget);
      final stats = h.modeRepo.statsOf(mode)!.stored;
      expect(stats[Difficulty.easy].completed, 1);
      expect(h.statsRepo.stored, GameStats());
      expect(h.gameRepo.stored, classic);

      await _tap(tester, CompletionScreen.newGameKey);
      expect(find.byType(GameScreen), findsOneWidget);
      expect(h.modeRepo.gameOf(mode).stored!.variant, mode.variant);
    });
  }

  testWidgets('o mini não oferece o Especialista', (tester) async {
    await Harness(settings: _pt).pump(tester);
    await _tap(tester, HomeScreen.modesKey);
    await _tap(tester, ModesScreen.modeKey(GameMode.mini));
    expect(find.byKey(VariantScreen.levelKey(Difficulty.hard)), findsOneWidget);
    expect(find.byKey(VariantScreen.levelKey(Difficulty.expert)), findsNothing);
  });

  testWidgets('cabe em 360x640 com fonte 2×, e as estatísticas separam', (
    tester,
  ) async {
    final h = Harness(settings: _pt);
    await h.pump(tester);
    tester.view.physicalSize = const Size(360, 640);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    await _open(tester, GameMode.mini, Difficulty.medium);
    expect(find.byType(GameScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
    final done = h.modeRepo.gameOf(GameMode.mini).stored!;
    h.modeRepo.statsOf(GameMode.mini)!.stored = GameStats().record(done);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    await _tap(tester, HomeScreen.statsKey);
    await tester.scrollUntilVisible(
      find.byKey(StatsScreen.modeKey(GameMode.mini, Difficulty.medium)),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Mini 6×6'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('toque e leitor de tela no mini', () {
    const side = Size.square(60);
    int? at(double x, double y) =>
        BoardPainter.cellAt(Offset(x, y), side, variant: Variant.mini);
    expect(at(0, 0), 0);
    expect(at(59, 59), 35);
    expect(at(35, 15), 9);
    // Do primeiro bloco para o vizinho da direita e, dali, para o de baixo.
    expect(BoardSemantics.jumpBox(7, 1, Variant.mini), 10);
    expect(BoardSemantics.jumpBox(10, 1, Variant.mini), 19);
    expect(BoardSemantics.jumpRow(31, 1, Variant.mini), 1);
  });
}
